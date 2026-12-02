# Mapeamento das respostas para o domínio

A CoinGecko é uma API de criptomoedas: não tem conta, saldo nem extrato. O app combina duas fontes:

1. **Backend bancário simulado** (`lib/data/remote/fake_backend/`): conta e extrato em BRL. Fica embutido no app como `HttpClientAdapter` do dio, então o APK funciona sozinho.
2. **CoinGecko** (`/coins/markets` e `/coins/{id}/market_chart`): cotação e dados de mercado das moedas da carteira e histórico de preço por período.

O motivo da escolha está em [ADR 0005](adr/0005-mapeamento-coingecko.md) e, para os endpoints de mercado, em [ADR 0008](adr/0008-cotacoes-de-mercado-e-historico.md).

## Backend simulado

### `GET /v1/account`

| Campo JSON | Domínio (`Account`) | Regra |
|---|---|---|
| `id` | `id` | `^[A-Za-z0-9_-]{1,64}$` |
| `holder_name` | `holderName` | não vazio |
| `currency` | — | precisa ser `BRL` |
| `opening_balance_cents` | `openingBalance` (`Money`) | inteiro em centavos |
| `opening_balance_at` | `openingBalanceAt` | ISO-8601, convertido para UTC |

Envelope inválido gera `ParsingException`, que vira `ParsingFailure`.

### `GET /v1/transactions?updated_after&cursor&limit`

Envelope: `{data: [...], next_cursor: string|null, server_time: ISO-8601}`.

| Campo JSON | Domínio (`Transaction`) | Regra |
|---|---|---|
| `id` | `id` | `^[A-Za-z0-9_-]{1,64}$` |
| `description` | `description` | 1 a 200 caracteres |
| `amount_cents` | `amount` (`Money`, sempre positivo) | inteiro ≥ 0 |
| `direction` | `direction` | `in` → `inflow`, `out` → `outflow` |
| `status` | `status` | `completed`, `pending`, `failed`, `reversed` |
| `method` | `method` | `pix`, `ted`, `boleto`, `card`, `salary`, `crypto_buy` → `cryptoBuy`, `crypto_sell` → `cryptoSell`, `refund` |
| `occurred_at`, `updated_at` | `occurredAt`, `updatedAt` | ISO-8601 com `Z` ou offset, convertidos para UTC |
| `counterparty.name`, `counterparty.document` | `Counterparty` | opcional; documento já mascarado (`***.456.789-**`) |
| `crypto.coin_id` | `CryptoTrade.coinId` | id da CoinGecko; obrigatório em `crypto_*` |
| `crypto.quantity` | `CryptoTrade.quantity` (`Decimal`) | string decimal > 0 |
| `crypto.unit_price_brl` | `CryptoTrade.unitPriceBrl` (`Decimal`) | string decimal > 0 |

Qualquer campo ausente, de tipo errado ou fora do domínio descarta só aquele item. Os demais itens da página são gravados, e a contagem de descartados vai para o relatório da sincronização e para o log, sem conteúdo.

### Regras de negócio sobre os dados

- **Saldo disponível** = saldo de abertura + Σ transações concluídas a partir de `opening_balance_at` (entradas − saídas).
- **A liquidar** = Σ pendentes (entradas − saídas), exibido fora do saldo.
- Falhas e estornadas não entram em saldo nem em totais; aparecem riscadas.
- **Totais e série do período**: só concluídas, agrupadas pelo dia no fuso do aparelho.

## CoinGecko

### `GET /api/v3/coins/markets?vs_currency=brl&ids=<ids>&sparkline=true&price_change_percentage=24h`

Uma chamada para todas as moedas com operação concluída (abertas e encerradas). Resposta: lista de objetos.

| Campo JSON | Domínio (`Quote`) | Regra |
|---|---|---|
| `id` | `coinId` | texto não vazio; ids não pedidos são ignorados |
| `current_price` | `priceBrl` (`Decimal`) | número > 0; sem ele o item é descartado |
| `symbol`, `name` | `symbol`, `name` | opcionais; texto vazio vira `null` |
| `price_change_percentage_24h` | `change24hPercent` | opcional |
| `high_24h`, `low_24h` | `high24h`, `low24h` | opcionais, > 0 |
| `market_cap`, `total_volume` | `marketCap`, `volume24h` | opcionais, ≥ 0 |
| `sparkline_in_7d.price` | `sparkline7d` (`List<Decimal>`) | opcional; valores inválidos descartados |
| — | `quotedAtUtc` | instante da busca (relógio do app), usado na validade de 60 s |

Resposta que não é lista gera `ParsingException`.

### `GET /api/v3/coins/{id}/market_chart?vs_currency=brl&days=<1|7|30|90|365>`

| Campo JSON | Domínio (`PriceHistory`) | Regra |
|---|---|---|
| `prices[i][0]` | `PricePoint.atUtc` | inteiro em ms desde a época, UTC |
| `prices[i][1]` | `PricePoint.priceBrl` (`Decimal`) | número > 0 |

Pontos inválidos são descartados e os demais ordenados por tempo. Sem nenhum ponto válido, a resposta vira `ParsingFailure`. O id da moeda é validado (`^[a-z0-9-]{1,64}$`) antes da chamada. `market_caps` e `total_volumes` não são usados.

### Arredondamento

O JSON traz preços como ponto flutuante. O `double` existe só no parsing: ele vira `Decimal` pela representação textual mínima (`Decimal.parse(n.toString())`, por exemplo `354610.12` → `354610.12`) e nunca é usado em contas.

O valor de uma posição é `quantidade × preço`, calculado em `Decimal` e convertido para centavos por `Money.fromDecimalBrl`, com arredondamento **half-even** (metade vai para o par):

| Reais | Centavos |
|---|---|
| 0,005 | 0 |
| 0,015 | 2 |
| 0,025 | 2 |
| 496,454 | 49645 |

Moedas sem cotação válida ficam de fora do total, e o card mostra "cotação indisponível" na posição e um aviso de total parcial.

## Custo médio

A posição de cada moeda é calculada no domínio (`LedgerCalculator.coinPositions`) só com compras e vendas concluídas, em ordem de `occurredAt` (empate pelo id):

- **Compra:** custo += valor pago; quantidade += q.
- **Venda:** custo baixado = custo × q ÷ quantidade, arredondado half-even para centavos; realizado += valor recebido − custo baixado; custo −= custo baixado; quantidade −= q. Quantidade zerada zera o custo.
- **Venda maior que a posição:** ignorada e contada em `skippedSells` (aparece como nota no detalhe da moeda).

Exemplo:

| Operação | Quantidade | Custo | Preço médio | Realizado |
|---|---|---|---|---|
| Compra 0,01 BTC por R$ 3.000,00 | 0,01 | R$ 3.000,00 | R$ 300.000,00 | — |
| Compra 0,01 BTC por R$ 4.000,00 | 0,02 | R$ 7.000,00 | R$ 350.000,00 | — |
| Venda 0,01 BTC por R$ 4.500,00 | 0,01 | R$ 3.500,00 | R$ 350.000,00 | R$ 1.000,00 |

Com cotação, valor atual = quantidade × preço (half-even para centavos) e resultado não realizado = valor atual − custo.

