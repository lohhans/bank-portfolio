# Lastro

Aplicativo Flutter de extrato e gestão financeira: saldo, entradas e saídas por período, extrato com filtros e busca, detalhes de cada transação e uma carteira cripto avaliada com cotações reais da [CoinGecko](https://www.coingecko.com/en/api), com gráfico de preço por período e resultado pelo custo médio.

O extrato vem de um backend bancário simulado embutido no app. Toda a pilha de rede é a mesma de um servidor real: cliente HTTP, retentativa, parsing e sincronização. As cotações, os dados de mercado e o histórico de preço vêm da API pública da CoinGecko. As justificativas estão em [docs/adr/0005-mapeamento-coingecko.md](docs/adr/0005-mapeamento-coingecko.md) e [docs/adr/0008-cotacoes-de-mercado-e-historico.md](docs/adr/0008-cotacoes-de-mercado-e-historico.md).

|<img width="1080" height="2400" alt="Screenshot_1796225292" src="https://github.com/user-attachments/assets/876b5104-db1b-42f8-b65b-36a06da75e5b" />|<img width="1080" height="2400" alt="Screenshot_1796225308" src="https://github.com/user-attachments/assets/445e78f1-3e9b-4b1a-bc77-e589eb0094d1" />|<img width="1080" height="2400" alt="Screenshot_1796225298" src="https://github.com/user-attachments/assets/ba12b72d-5795-4f71-8874-4891d5064126" />|<img width="1080" height="2400" alt="Screenshot_1796225318" src="https://github.com/user-attachments/assets/652d06e9-bd19-49a9-a805-971477631bc5" />|
|---|---|---|---|

## Sumário

- [Telas](#telas)
- [Pré-requisitos](#pré-requisitos)
- [Configuração](#configuração)
- [Execução](#execução)
- [Testes](#testes)
- [APK de release](#apk-de-release)
- [Ícone do app](#ícone-do-app)
- [CI](#ci)
- [Arquitetura](#arquitetura)
- [Decisões técnicas](#decisões-técnicas)
- [Limitações conhecidas](#limitações-conhecidas)

## Telas

| Tela | Rota | O que mostra |
|---|---|---|
| Dashboard | `/` | Saldo (com a explicação de como é calculado), entradas e saídas do período, gráfico, resumo da carteira cripto e transações recentes |
| Extrato | `/extrato` | Transações agrupadas por dia, com filtros combinados, busca e paginação |
| Detalhe da transação | `/extrato/transacao/:id` | Todos os dados da transação, com cópia do identificador |
| Carteira | `/cripto` | Valor atual, custo, resultado, distribuição por moeda, moedas com minigráfico de 7 dias e moedas encerradas |
| Detalhe da moeda | `/cripto/:coinId` | Preço, gráfico por período (24h a 1 ano), dados de mercado, minha posição pelo custo médio e as operações da moeda |
| Ajustes | `/ajustes` | Tema, idioma e, no dev, a simulação de rede |

## Pré-requisitos

| Ferramenta | Versão |
|---|---|
| Flutter | 3.50.1 (stable) |
| Dart | 3.14.0 |
| JDK | 21 |
| Android SDK | API 34 ou superior (`minSdk` 24) |
| openssl | qualquer versão recente (só para os testes de certificate pinning) |

O alvo é Android. A pasta `ios/` existe, mas o app não foi validado em iOS.

## Configuração

As variáveis de ambiente ficam em arquivos lidos por `--dart-define-from-file`. Só o exemplo é versionado:

```bash
cp .env.example .env.dev
cp .env.example .env.prod
```

No `.env.prod`, use `PINNING_ENABLED=true` (o CI já gera o arquivo assim). Com o valor do exemplo (`false`), o APK de produção sai sem certificate pinning.

| Variável | Uso | Sem valor |
|---|---|---|
| `COINGECKO_API_KEY` | Chave gratuita do [plano Demo da CoinGecko](https://www.coingecko.com/en/api/pricing), enviada no header `x-cg-demo-api-key` | Usa o endpoint público, com limite menor |
| `SENTRY_DSN` | DSN de um projeto no [Sentry](https://sentry.io) | Observabilidade desligada |
| `PINNING_ENABLED` | `true` liga o certificate pinning da CoinGecko | Desligado |

O plano Demo da CoinGecko permite 10 mil chamadas por mês, e o limite por minuto varia com o tráfego (a documentação cita de 30 a 100). Requisições com erro também contam. O app faz no máximo uma chamada por atualização de cotações e mantém cache de 60 segundos.

O código gerado (drift e localização) não é versionado. Gere-o depois de baixar as dependências:

```bash
flutter pub get
```

```bash
bash tool/generate.sh
```

## Execução

Há dois flavors: `dev`, com log de rede e painel de simulação de falhas em Ajustes, e `prod`.

```bash
flutter run --flavor dev -t lib/main_dev.dart --dart-define-from-file=.env.dev
```

```bash
flutter run --flavor prod -t lib/main_prod.dart --dart-define-from-file=.env.prod
```

No flavor dev, a tela de Ajustes tem duas seções de simulação de rede: uma para o backend bancário (latência alta, falhas 503, limite de requisições, falta de conexão e respostas malformadas) e outra para a CoinGecko (latência alta, falhas 503, limite de requisições e falta de conexão).

### Roteiro de demonstração da Carteira

1. **Sem conexão:** abra a Carteira e ligue o modo avião. Os valores continuam na tela, vindos do cache, e o aviso de dados desatualizados aparece. Ao desligar, o app sincroniza e o aviso some.
2. **Limite de requisições:** em Ajustes, ligue "Forçar limite de requisições (429)" na seção da CoinGecko e puxe para atualizar a Carteira. O aviso mostra a contagem regressiva e tenta de novo sozinho, mantendo as cotações do cache. O extrato continua sincronizando, porque a simulação da CoinGecko é separada.
3. **Troca rápida de período:** no detalhe de uma moeda, toque em vários períodos seguidos. A busca anterior é cancelada e só o último período aparece. O gráfico anterior fica esmaecido até o novo chegar.

## Testes

Testes unitários, de widget e golden:

```bash
flutter test
```

Cobertura de domínio e ViewModels (piso de 70%, verificado no CI):

```bash
flutter test --coverage
```

```bash
dart run tool/coverage_check.dart coverage/lcov.info --min 70
```

Relatório HTML de cobertura (requer `lcov`):

```bash
genhtml coverage/lcov.info -o coverage/html
```

Os golden tests usam o modo CI do [alchemist](https://pub.dev/packages/alchemist), com texto em blocos, para o resultado ser igual em qualquer máquina. Depois de uma mudança visual intencional, regenere as imagens:

```bash
flutter test --update-goldens test/goldens
```

Teste de integração, com um emulador ou aparelho Android conectado:

```bash
flutter test integration_test --flavor dev --dart-define-from-file=.env.example
```

| Camada | O que é testado |
|---|---|
| Domínio | Dinheiro em centavos e arredondamento half-even, saldo, totais, série do gráfico, carteira cripto, virada de dia por fuso, períodos e casos de borda (valores zerados, 10 mil transações, intervalo inválido) |
| Dados | Retentativa e backoff (429 com `Retry-After`), mapeamento de falhas, parsing defensivo, backend simulado, banco cifrado, paginação keyset, busca sem acento, sincronização incremental e interrompida, cache e cancelamento de cotações, pinning |
| ViewModels | Todas as transições de estado, debounce da busca, descarte de respostas antigas, deduplicação do carregamento ao rolar |
| Widgets | Estados de carregamento, vazio, erro e sem conexão; filtros; navegação preservando filtros e rolagem; acessibilidade (alvo de toque, rótulos, contraste, fonte 2,0) |
| Integração | Fluxo dashboard → extrato → filtro → detalhe → voltar, consistência do saldo com o domínio e banco cifrado no aparelho |

## APK de release

Sem keystore própria, o APK de release é assinado com a chave de debug. Isso basta para testes internos, mas não serve para publicação. Para assinar com uma chave própria:

1. Gere a keystore (o `keytool` vem com o JDK) fora do repositório:

   ```bash
   keytool -genkey -v -keystore ~/lastro-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias lastro
   ```

2. Crie `android/key.properties`, que está no `.gitignore`:

   ```properties
   storeFile=/caminho/absoluto/lastro-upload.jks
   storePassword=...
   keyAlias=lastro
   keyPassword=...
   ```

3. Gere o APK ofuscado:

   ```bash
   flutter build apk --release --flavor prod -t lib/main_prod.dart --dart-define-from-file=.env.prod --obfuscate --split-debug-info=build/symbols
   ```

O APK fica em `build/app/outputs/flutter-apk/app-prod-release.apk`. Os símbolos em `build/symbols` servem para ler stack traces ofuscados (e podem ser enviados ao Sentry).

## Ícone do app

O ícone são três barras empilhadas, como lingotes: a base dourada é o lastro, a do meio branca e o topo verde, a mesma cor das entradas. As imagens-fonte ficam em `assets/icons/` e cada flavor tem a sua configuração do [icons_launcher](https://pub.dev/packages/icons_launcher):

| Flavor | Configuração | Fundo |
|---|---|---|
| prod | `icons_launcher-prod.yaml` | Navy `#0B2545` |
| dev | `icons_launcher-dev.yaml` | Âmbar escuro `#4A3410`, para distinguir do prod quando os dois estão instalados |

Os dois geram o ícone adaptativo (fundo por cor, símbolo `foreground.png` dentro da área segura e o monocromático do Android 13 para ícones temáticos), o ícone legado e a imagem de 512 px da Play Store, em `android/app/src/<flavor>/`. Para regerar depois de mudar as imagens:

```bash
dart run icons_launcher:create --flavors dev,prod
```

## CI

Três workflows em `.github/workflows/`:

| Workflow | Quando roda | O que faz |
|---|---|---|
| `ci.yml` | Todo PR e push na `main` | Formatação, análise estática, testes com cobertura, piso de 70%, relatório HTML e APK release ofuscado como artefato |
| `integration.yml` | PR para a `main` e manual | Teste de integração num emulador Android (API 34) |
| `release.yml` | Tag `v*` | Confere se a tag bate com o `version` do pubspec e publica um GitHub Release com os APKs ofuscados de prod e de dev, cada um com seus símbolos |

### Publicar uma versão

1. Num PR, atualize `version` no `pubspec.yaml` (ex.: `1.0.2+3`; o número depois do `+` é o versionCode e precisa sempre aumentar).
2. Depois do merge, crie a tag no commit da `main` e envie: `git tag v1.0.2 && git push origin v1.0.2`.

Se a tag não for `v` + a versão do pubspec, a release falha logo no primeiro passo (`tool/check_release_version.sh`). A release traz:

| Arquivo | Conteúdo |
|---|---|
| `lastro-vX.Y.Z-prod.apk` | App de produção (`dev.lohhans.lastro`), com certificate pinning |
| `lastro-vX.Y.Z-dev.apk` | App de dev (`dev.lohhans.lastro.dev`), instala ao lado do prod e tem o painel de simulação de rede nos Ajustes |
| `lastro-vX.Y.Z-<flavor>-symbols.tar.gz` | Símbolos para ler stack traces ofuscados de cada APK |

Secrets opcionais do repositório: `COINGECKO_API_KEY`, `SENTRY_DSN` e, para assinar com chave própria, `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` e `ANDROID_KEY_PASSWORD`.

## Arquitetura

MVVM em três camadas, com o domínio no centro e sem dependência de Flutter:

```
lib/
  app/           composição de dependências, rotas, tema, i18n, observabilidade
  core/          Result, Failure, Debouncer, SingleFlight, relógio, logger
  domain/        entidades, regras financeiras, contratos de repositório, casos de uso
  data/          rede (dio), backend simulado, CoinGecko, banco cifrado, repositórios
  presentation/  ViewModels (Cubit) e telas
```

Diagramas e fluxo de dados: [docs/architecture.md](docs/architecture.md). Como as respostas viram dados do domínio: [docs/api-mapping.md](docs/api-mapping.md).

## Decisões técnicas

| ADR | Assunto |
|---|---|
| [0001](docs/adr/0001-arquitetura-mvvm-em-camadas.md) | Arquitetura MVVM em camadas |
| [0002](docs/adr/0002-gerenciamento-de-estado-cubit.md) | Gerenciamento de estado com Cubit |
| [0003](docs/adr/0003-fonte-unica-banco-local-e-sincronizacao.md) | Banco local como fonte única e sincronização |
| [0004](docs/adr/0004-modelagem-de-erros.md) | Modelagem de erros |
| [0005](docs/adr/0005-mapeamento-coingecko.md) | Mapeamento da CoinGecko para o domínio |
| [0006](docs/adr/0006-seguranca.md) | Segurança |
| [0007](docs/adr/0007-estrategia-de-testes.md) | Estratégia de testes |
| [0008](docs/adr/0008-cotacoes-de-mercado-e-historico.md) | Cotações de mercado e histórico de preço |

## Limitações conhecidas

- **Backend simulado.** O extrato é gerado no próprio app a partir de uma semente e de uma data âncora gravada na primeira execução. Trocar por um backend real significa trocar o `HttpClientAdapter` do cliente bancário.
- **Histórico completo na primeira sincronização.** Funciona bem para uma conta com um ano de dados (cerca de 650 transações). Para contas com anos de histórico, o próximo passo seria sincronizar por janela de datas.
- **Leituras do dashboard.** Cada gravação no banco recalcula o resumo a partir de todas as transações. Com um ano de dados isso é imperceptível; para volumes muito maiores, o caminho seria agregar no SQL.
- **Chave da CoinGecko no APK.** Variáveis de `--dart-define` são compiladas no app e podem ser extraídas. Para uma chave Demo gratuita o risco é aceitável; uma chave paga deveria ficar atrás de um backend próprio.
- **Páginas que completam o dia.** Para nunca dividir um dia local entre páginas, uma página pode passar de 30 itens.
- **Biometria.** Se o aparelho não tiver biometria nem PIN, padrão ou senha cadastrados, o saldo oculto é exibido sem autenticação.
- **Pinning de CA.** Se a CoinGecko trocar de autoridade certificadora para uma fora da lista pinada, as cotações deixam de carregar até uma nova versão do app. Pinar a raiz, e não o certificado folha, evita quebrar a cada renovação do certificado.
- **iOS não validado.** O projeto tem a pasta `ios/`, mas nada foi testado nessa plataforma.
- **Licença do SQLite3MultipleCiphers.** A criptografia do banco usa o [SQLite3MultipleCiphers](https://github.com/utelle/SQLite3MultipleCiphers), que tem licença própria (MIT) além do domínio público do SQLite.
