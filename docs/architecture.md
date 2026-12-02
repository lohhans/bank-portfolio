# Arquitetura

## Camadas

O app segue MVVM em três camadas. A regra de dependência aponta para o domínio: apresentação e dados conhecem o domínio, e o domínio não conhece nenhuma das duas. Só `lib/app` (a raiz de composição) importa todas as camadas.

```mermaid
flowchart LR
    subgraph presentation[Apresentação]
        V[Views<br/>widgets] --> VM[ViewModels<br/>Cubit]
    end
    subgraph domain[Domínio · Dart puro]
        UC[Casos de uso] --> R[Contratos de<br/>repositório]
        UC --> LC[LedgerCalculator<br/>regras financeiras]
        E[Entidades<br/>Money, Transaction, Period]
    end
    subgraph data[Dados]
        RI[Repositórios] --> DB[(SQLite cifrado<br/>drift + SQLite3MC)]
        RI --> API[BankApiClient]
        RI --> CG[CoinGeckoClient]
        API --> FB[FakeBankBackend<br/>HttpClientAdapter]
        CG --> NET[(api.coingecko.com)]
    end
    VM --> UC
    RI -. implementa .-> R
    APP[app/ · AppDependencies] -. monta .-> VM
    APP -. monta .-> RI
```

| Camada | Pasta | Pode importar |
|---|---|---|
| Núcleo | `lib/core` | só Dart (`equatable`); inclui a config da simulação de rede do dev (`core/simulation`) |
| Domínio | `lib/domain` | núcleo, `decimal`, `equatable`, `meta`, `rxdart` |
| Dados | `lib/data` | domínio, núcleo, dio, drift, storage |
| Apresentação | `lib/presentation` | domínio, núcleo, Flutter, flutter_bloc, go_router; exceções: `app/theme` (tema e cores da marca) e `app/l10n` (traduções geradas) |
| Composição | `lib/app` | todas |

O teste `test/architecture/layer_boundaries_test.dart` lê os imports de cada arquivo de `lib/` e falha se uma camada importar algo fora dessa tabela. As duas exceções da apresentação ficam listadas no teste, com o motivo. Os nomes das rotas (`AppRoutes`) ficam em `presentation/shared`, para a apresentação não depender do router, que fica em `app/` e importa as páginas.

A injeção de dependência é por construtor. `AppDependencies.create` monta os repositórios e os casos de uso, e o `LastroApp` os expõe com `RepositoryProvider`. Cada rota cria o seu ViewModel a partir deles. Não há service locator.

## Fonte única de verdade

O banco local é a única fonte lida pelas telas. A rede só alimenta o banco.

```mermaid
flowchart LR
    BE[Backend simulado] -- sincronização incremental --> DB[(SQLite cifrado)]
    CG[CoinGecko] -- cotações (60 s) e histórico por período --> DB
    DB -- streams --> D[Dashboard]
    DB -- consultas paginadas --> X[Extrato]
    DB -- stream por id --> T[Detalhe]
```

Saldo, totais, série do gráfico e carteira cripto são calculados pelo `LedgerCalculator` sobre os dados do banco. Como as três telas leem a mesma fonte e usam o mesmo formatador, o valor de uma transação é idêntico no dashboard, no extrato e no detalhe. O teste de integração confere isso.

## Sincronização

```mermaid
sequenceDiagram
    participant UI as SyncStatusViewModel
    participant S as SyncRepositoryImpl
    participant API as Backend simulado
    participant DB as SQLite cifrado
    UI->>S: sync() (abertura, retorno ao app, pull-to-refresh, retry)
    Note over S: SingleFlight: chamadas concorrentes<br/>recebem o mesmo Future
    S->>API: GET /account
    loop até next_cursor = null
        S->>API: GET /transactions?updated_after=…&cursor=…
        API-->>S: página (até 100 itens)
        S->>DB: upsert da página (uma transação)
    end
    S->>DB: conta + updated_after + last_synced_at (uma transação)
    S-->>UI: SyncStatus(lastSyncedAt)
    Note over S,DB: Em falha: o que foi gravado fica,<br/>o marcador não avança e a falha é persistida
```

- **Incremental:** `updated_after` recebe o `server_time` da primeira página da última sincronização completa. Itens que mudam de estado (pendente → concluída, concluída → estornada) voltam com `updated_at` novo e são reaplicados por `id`.
- **Interrupção:** se a rede cai na página 3, as páginas 1 e 2 ficam gravadas, o marcador não avança e a próxima sincronização refaz o trecho sem duplicar (upsert por `id`).
- **Consistência:** a conta só é gravada no fim. Antes disso o dashboard fica em carregamento e não mostra um saldo calculado sobre um extrato pela metade.

## Fluxo de uma tela: dashboard

```mermaid
sequenceDiagram
    participant V as DashboardPage
    participant VM as DashboardViewModel
    participant UC as WatchDashboardSummary
    participant R as LedgerRepositoryImpl
    participant DB as SQLite
    V->>VM: start()
    VM->>UC: call(período)
    UC->>R: watchLedger()
    R->>DB: watch(conta) + watch(transações)
    DB-->>R: linhas (a cada mudança)
    R-->>UC: Ledger (entidades)
    UC-->>VM: DashboardSummary (saldo, totais, série, recentes)
    VM-->>V: DashboardState imutável
```

"Hoje" é recalculado pelo relógio a cada emissão, então o período acompanha a virada do dia sem reabrir a tela.

## Rede

Os dois clientes HTTP usam a mesma fábrica (`createDio`):

- somente HTTPS (base URL validada e `network_security_config` sem texto puro);
- retentativa em GET para 429, 503, timeout e erro de conexão: até 3 tentativas, backoff exponencial a partir de 500 ms com jitter total, respeitando `Retry-After` limitado a 30 s;
- log sanitizado só no dev (método, caminho, status e duração);
- no prod com DSN, breadcrumbs e tracing do Sentry;
- na CoinGecko, header da chave Demo, com `PINNING_ENABLED` pinning de CA e, no dev, a simulação de rede própria (`ChaosHttpAdapter`).

O backend simulado respeita a conectividade real do aparelho (`NetworkStatus`, via `connectivity_plus`): sem rede ele fica inalcançável, como um servidor de verdade. O `SyncStatusViewModel` observa as mudanças de conexão: ao perder a rede, a tentativa de sincronização falha como `OfflineFailure` e o aviso "sem conexão" aparece; ao voltar, sincroniza e o aviso some.

`FailureMapper` é o único ponto que converte exceções em `Failure`. Daí para cima, tudo trafega como `Result`.

## Como investigar lentidão ou consumo excessivo

- **App:** Flutter DevTools (Performance e CPU profiler para jank, Memory para vazamentos, Network para as chamadas). As listas usam slivers com builders, e o `buildWhen`/`select` dos Cubits limita rebuilds.
- **API:** o log do flavor dev mostra cada requisição com duração. O painel de caos permite reproduzir latência, 429 e falhas. No prod, o tracing do Sentry (`sentry_dio`) mede a duração das requisições.
- **Consumo da CoinGecko:** uma chamada de mercado por atualização (todas as moedas juntas, cache de 60 s) e uma de histórico por moeda e período fora da validade (5 min a 6 h). Chamadas iguais são reaproveitadas e as superadas, canceladas. Sem polling. Detalhes no [ADR 0008](adr/0008-cotacoes-de-mercado-e-historico.md).
