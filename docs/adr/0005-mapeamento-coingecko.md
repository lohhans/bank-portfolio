# ADR 0005: Mapeamento da CoinGecko para o domínio bancário

## Contexto
A API indicada (CoinGecko) é de criptomoedas: não tem conta, saldo nem extrato. O desafio permite usar a API "e/ou" um backend simulado, desde que o mapeamento seja documentado. O APK precisa funcionar no aparelho do avaliador sem nada rodando na máquina dele, e o plano gratuito tem limite de requisições.

## Decisão
**Conta em BRL com carteira cripto cotada pela CoinGecko.**

- O extrato (todos os métodos e status) vem de um backend simulado embutido como `HttpClientAdapter` do dio. Ele é determinístico por semente e evolui com o tempo: transações novas aparecem, pendentes liquidam e há estornos.
- Compras e vendas de cripto entram no extrato em BRL, com moeda, quantidade e cotação da execução.
- A CoinGecko (`/simple/price`) cota as moedas que o usuário possui: avalia a carteira no dashboard e mostra a cotação atual no detalhe. Com uma chamada por atualização e cache de 60 s, o limite do plano gratuito não é atingido em uso normal.
- A carteira cripto fica separada do saldo disponível, para o saldo não oscilar com o mercado.

O mapeamento campo a campo está em [docs/api-mapping.md](../api-mapping.md).

## Alternativas consideradas
- **Extrato derivado só da variação de preço da CoinGecko:** uma fonte remota só, mas sem status reais (pendente, estornada), com descrições pobres e um modelo financeiro difícil de defender.
- **Backend simulado hospedado (Vercel, Supabase) + CoinGecko:** HTTP real de ponta a ponta, mas infraestrutura extra e o risco de o serviço sair do ar (ou pausar por inatividade) e quebrar o APK do avaliador.
- **json-server local:** o APK não alcança um servidor na máquina do desenvolvedor.

## Consequências
- O app usa a API exigida de verdade e convive com o limite real dela.
- O backend simulado permite exercitar paginação, sincronização incremental, 429, falhas e payload malformado de forma reproduzível (painel de caos no dev).
- Há duas fontes de dados para explicar; este ADR e o mapeamento existem para isso.
