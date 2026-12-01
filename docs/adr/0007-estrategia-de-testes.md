# ADR 0007: Estratégia de testes

## Contexto
Testes pesam 20% da avaliação. O desafio pede pirâmide equilibrada, testes determinísticos, casos de borda financeiros e ao menos 70% de cobertura em domínio e ViewModels.

## Decisão
| Nível | Ferramentas | Foco |
|---|---|---|
| Unitário | `flutter_test`, `fake_async`, `mocktail` | Regras financeiras, tempo e fuso, parsing, retentativa, sincronização, cache |
| ViewModel | `bloc_test`, fakes dos repositórios | Transições de estado, debounce, descarte de respostas antigas, deduplicação |
| Widget | `flutter_test`, `MockCubit` | Estados de carregamento, vazio, erro e offline; filtros; navegação preservando estado; diretrizes de acessibilidade |
| Golden | `alchemist` (modo CI) | Três telas em claro, escuro e fonte 2x |
| Integração | `integration_test` em emulador | Fluxo principal e consistência do saldo com o domínio; banco cifrado no aparelho |

- **Determinismo:** relógio (`Clock`) e fuso (`TimeZoneConverter`) injetados; backend simulado por semente; sleeps injetados no backoff; banco em memória nos testes de dados.
- **Fakes antes de mocks:** os repositórios têm fakes simples. `mocktail` só para fronteiras de plataforma (secure storage, `local_auth`) e ViewModels em testes de widget.
- **Infraestrutura real onde é barato:** drift sobre SQLite em memória, HTTPS local com CAs geradas na execução para o pinning e criptografia do banco verificada no host.
- **Cobertura:** `tool/coverage_check.dart` falha o CI abaixo de 70% em domínio + ViewModels e também se algum arquivo com código não for carregado por nenhum teste.

## Casos indispensáveis
Saldo com cada status; arredondamento half-even; 10 mil transações; virada de dia em UTC−3; período personalizado inválido; virada da meia-noite com a tela aberta; busca com acento, `%` e `_`; sincronização interrompida na página 3; 429 com `Retry-After`; cotação ausente para uma moeda; filtros e rolagem preservados ao voltar do detalhe.

## O que ficou sem cobertura automatizada
- **Biometria com digital cadastrada:** depende de interação com o sistema. O fluxo sem credencial (exibe direto) foi verificado no emulador, e o adapter tem testes com mock.
- **`FLAG_SECURE`:** verificado manualmente (a captura do prod sai preta).
- **Envio real ao Sentry:** depende de DSN e rede. O scrubber e a configuração têm testes.
- **iOS:** sem ambiente macOS.

## Consequências
- Mais de 240 testes rodam em cerca de 10 segundos, e o CI é rápido o bastante para cada PR.
- Os goldens em modo CI não pegam diferenças de fonte, em troca de não falharem entre máquinas.
