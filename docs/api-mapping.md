# Mapeamento das respostas para o domínio

A CoinGecko é uma API de criptomoedas: não tem conta, saldo nem extrato. O app combina duas fontes:

1. **Backend bancário simulado** (`lib/data/remote/fake_backend/`): conta e extrato em BRL. Fica embutido no app como `HttpClientAdapter` do dio, então o APK funciona sozinho.
2. **CoinGecko** (`/simple/price`): cotação atual das moedas que o usuário tem, usada para avaliar a carteira cripto e mostrar a cotação atual no detalhe de compras e vendas.

O motivo da escolha está em [ADR 0005](adr/0005-mapeamento-coingecko.md).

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

`GET /api/v3/simple/price?ids=bitcoin,ethereum,solana&vs_currencies=brl&include_24hr_change=true&include_last_updated_at=true`

```json
{"bitcoin": {"brl": 354610.12, "brl_24h_change": -1.5, "last_updated_at": 1764523920}}
```

| Campo JSON | Domínio (`Quote`) | Regra |
|---|---|---|
| chave do objeto | `coinId` | só os ids pedidos são lidos |
| `brl` | `priceBrl` (`Decimal`) | número > 0 |
| `brl_24h_change` | `change24hPercent` (`Decimal?`) | opcional |
| — | `quotedAtUtc` | instante da busca (relógio do app), usado na validade de 60 s |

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
