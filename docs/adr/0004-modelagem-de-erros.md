# ADR 0004: Modelagem de erros

## Contexto
Nenhuma exceção crua pode chegar à interface, e cada tipo de falha tem uma reação diferente: rede, limite de requisições, dados inválidos, armazenamento.

## Decisão
- `Result<T>` selado (`Ok`/`Err`), implementado no projeto, sem dependência externa.
- `Failure` selada com casos específicos: `OfflineFailure`, `TimeoutFailure`, `RateLimitedFailure(retryAfter)`, `ServerFailure(statusCode)`, `ParsingFailure`, `StorageFailure`, `NotFoundFailure`, `PinningFailure`, `BiometricFailure`, `ValidationFailure(code)` e `UnexpectedFailure`.
- `FailureMapper` é o único ponto que converte exceções (dio, socket, TLS, parsing) em `Failure`. Repositórios capturam e devolvem `Result`.
- **Retentativa na rede:** só em GET, para 429, 503, timeout e erro de conexão; até 3 tentativas, backoff exponencial com jitter total, `Retry-After` limitado a 30 s.
- **Parsing defensivo:** item inválido é descartado e contado; envelope inválido vira `ParsingFailure`.
- **Interface:** erro de tela inteira só quando não há dados locais; com dados, um aviso discreto e "tentar de novo". Mensagens distintas para sem conexão, limite de requisições e erro genérico.

## Alternativas consideradas
- **`dartz`/`fpdart` (Either):** API maior do que o necessário e uma dependência a mais.
- **Exceções tipadas até o ViewModel:** obrigam `try/catch` em todo ViewModel e facilitam esquecer um caso.

## Consequências
- O compilador obriga a tratar os dois lados do `Result`, e `switch` sobre `Failure` selada é exaustivo.
- Falhas da sincronização são persistidas como código, então o aviso sobrevive a reiniciar o app.
