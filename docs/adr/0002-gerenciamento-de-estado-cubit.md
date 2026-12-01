# ADR 0002: Gerenciamento de estado com Cubit

## Contexto
É preciso gerenciar estado com estados imutáveis, testar ViewModels de forma determinística e lidar com debounce, cancelamento e deduplicação.

## Decisão
Cada ViewModel é um `Cubit` (`flutter_bloc`) que emite estados imutáveis (`Equatable`). As Views leem com `BlocBuilder`/`context.select` e chamam métodos do ViewModel. Debounce, descarte de respostas antigas (contador de geração) e deduplicação do carregamento ao rolar ficam no ViewModel do extrato, testados com `fake_async` e `bloc_test`.

Estado global (sincronização, saldo oculto, ajustes) fica em Cubits criados na raiz do app.

## Alternativas consideradas
- **Provider + ChangeNotifier (guia oficial de arquitetura do Flutter):** menos código, mas o ChangeNotifier é mutável e a imutabilidade depende de disciplina. O controle de rebuilds também é mais manual.
- **Riverpod:** junta injeção de dependência e estado e facilita overrides em testes, mas tem curva maior, e o mapeamento para "ViewModel" exige mais explicação.
- **Bloc com eventos:** os transformers (`restartable`, `droppable`) ajudariam no debounce, mas o volume de eventos não compensa nesse tamanho de app.

## Consequências
- Estados comparáveis por valor tornam os testes de ViewModel diretos.
- Um pouco mais de código por tela (estado + ViewModel), aceito pela previsibilidade.
