# ADR 0001: Arquitetura MVVM em camadas

## Contexto
O desafio pede MVVM com separação clara entre apresentação (View e ViewModel), domínio (entidades, casos de uso e contratos) e dados (datasources, DTOs e mappers), além de injeção de dependência por abstrações e uma base pronta para crescer em equipe.

## Decisão
- Três camadas: `presentation` → `domain` ← `data`. O domínio é Dart puro e não importa Flutter, dio, drift nem storage.
- `core` guarda tipos transversais (`Result`, `Failure`, `Debouncer`, `SingleFlight`, `Clock`, `AppLogger`).
- `app` é a raiz de composição (`AppDependencies`): monta repositórios e casos de uso e os expõe por `RepositoryProvider`. Cada rota cria o seu ViewModel. A injeção é sempre por construtor, sem service locator.
- Casos de uso finos, um por intenção (`WatchDashboardSummary`, `FetchStatementPage`, `SyncLedger`…). As regras financeiras ficam num serviço de domínio puro (`LedgerCalculator`), testável sem mocks.
- Organização por camada no topo e por feature dentro de `presentation`.

## Alternativas consideradas
- **Feature-first no topo** (`features/statement/{data,domain,presentation}`): escala melhor com muitas features e muitas equipes, mas com três telas que compartilham o mesmo extrato duplicaria contratos. Fica como evolução natural se o app crescer.
- **Clean Architecture com um caso de uso por método e mappers em todas as fronteiras:** mais cerimônia do que o problema pede.
- **Service locator (`get_it`):** esconde dependências e torna a inversão de controle implícita.

## Consequências
- O domínio tem a maior cobertura e os testes mais rápidos.
- Trocar o backend simulado por um real afeta só `data` e a composição.
- Há algum código de ligação (casos de uso que só repassam chamadas), aceito em troca de uma fronteira explícita.
- As fronteiras são verificadas por um teste (`test/architecture/layer_boundaries_test.dart`), que falha se uma camada importar o que não pode. A apresentação tem duas exceções documentadas no teste: o tema e as traduções geradas, que ficam em `app/`.
