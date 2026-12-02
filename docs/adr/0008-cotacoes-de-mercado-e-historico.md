# ADR 0008: Cotações de mercado e histórico de preço

## Contexto
A carteira cripto ganha duas telas: a Carteira (valor, custo, resultado, distribuição e minigráfico de 7 dias por moeda) e o detalhe da moeda (gráfico por período, dados de mercado, posição pelo custo médio e operações). Até aqui o app só usava `/simple/price`, que traz preço e variação de 24h.

Dois requisitos guiam a escolha: o valor de uma moeda precisa ser o mesmo em todas as telas (fonte única de verdade) e o plano Demo da CoinGecko tem limite de cerca de 30 chamadas por minuto.

## Decisão
**`/coins/markets` passa a ser a única fonte de preço, e `/coins/{id}/market_chart` fornece o histórico.**

- Uma chamada a `/coins/markets` traz, para todas as moedas da carteira, preço, variação de 24h, máxima e mínima de 24h, capitalização, volume e o minigráfico de 7 dias. Ela alimenta a home, a Carteira e o cabeçalho do detalhe. O resultado fica na tabela `quotes` (esquema 2, com migração).
- O histórico de cada moeda e período fica na tabela `price_histories`, com validade por período.
- Trocar de período cancela a busca anterior, e a resposta tardia dela nunca é gravada.

| Dado | Validade |
|---|---|
| Cotações de mercado | 60 s |
| Histórico 24h | 5 min |
| Histórico 7d e 30d | 1 h |
| Histórico 90d e 1a | 6 h |

**Orçamento de chamadas:** no uso normal, no máximo 1 chamada de mercado por minuto mais 1 de histórico por troca de período fora da validade. Pull-to-refresh força a atualização. Com 429, a tela mantém o cache e mostra a espera (`Retry-After`, ou 30 s sem ele) antes de tentar de novo.

## Alternativas consideradas
- **Manter `/simple/price` e acrescentar `/coins/markets` e `/market_chart`:** não mexe no que funciona, mas o preço passa a vir de duas chamadas feitas em momentos diferentes. A Carteira e a home poderiam mostrar valores diferentes para a mesma moeda, e o consumo de chamadas aumenta.
- **Manter `/simple/price` e montar os minigráficos com `/market_chart`:** uma chamada por moeda só para os minigráficos, e sem capitalização nem volume.

## Consequências
- Um só tipo de cotação (`Quote`) com dados de mercado opcionais; campos ausentes ou inválidos ficam `null` sem descartar o item. Sem preço válido, o item é descartado.
- O banco vai para o esquema 2. Bancos existentes recebem as colunas novas e a tabela de histórico sem perder as cotações salvas.
- No flavor dev, a CoinGecko tem simulação de rede própria (latência, 503, 429 e sem conexão), separada da do backend bancário.
