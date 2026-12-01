# ADR 0003: Banco local como fonte única e sincronização incremental

## Contexto
Saldo, totais e valores precisam ser coerentes entre dashboard, extrato e detalhe. O app precisa funcionar sem rede, mostrando os últimos dados com aviso, e evitar chamadas duplicadas.

## Decisão
- Um SQLite local (drift, cifrado) é a única fonte lida pelas telas. A rede só alimenta o banco.
- **Sincronização incremental** por `updated_after` com paginação por cursor. Cada página é gravada numa transação; a conta e o marcador só são gravados no fim, juntos. Uma interrupção mantém o que foi gravado e a próxima sincronização retoma sem duplicar (upsert por `id`).
- `SingleFlight` garante uma sincronização por vez. Ela dispara na abertura, no pull-to-refresh, no "tentar de novo" e ao voltar ao app quando a última tem 5 minutos ou mais.
- **Extrato:** paginação keyset (`occurred_at` desc, `id` desc), 30 itens, sem dividir um dia local entre páginas. Busca sem acento e sem diferença de maiúsculas, com `LIKE` escapado.
- **Cotações:** tabela própria com validade de 60 s, deduplicação de chamadas iguais e cancelamento da chamada superada.
- Status de sincronização e última falha persistidos. A interface mostra "atualizado há N min" e um aviso quando a última tentativa falhou ou não há rede.

## Alternativas consideradas
- **API como fonte principal com cache por consulta:** o cancelamento apareceria no fluxo principal, mas a coerência entre telas dependeria de invalidar vários caches ao mesmo tempo. Sem rede, só funcionariam consultas já feitas, e os cálculos do domínio exigiriam baixar o período inteiro de qualquer forma.
- **Hive/Isar:** sem SQL para filtros combinados e paginação keyset; criptografia menos madura.

## Consequências
- Coerência por construção: todas as telas usam a mesma fonte e o mesmo formatador.
- A busca e os filtros não vão à rede, então o cancelamento de requisições obsoletas aparece na sincronização e nas cotações.
- A primeira sincronização baixa o histórico inteiro (cerca de 650 transações por ano). Para contas grandes, o próximo passo seria sincronizar por janela de datas.
