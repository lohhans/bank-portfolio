# ADR 0006: Segurança

## Contexto
É um app financeiro: dados de conta no aparelho, chave de API, logs e um APK que será distribuído para QA.

## Decisão
| Risco | Mitigação |
|---|---|
| Segredos no código ou no Git | Configuração por `--dart-define-from-file`; só `.env.example` é versionado; `.env.*`, `key.properties` e keystores no `.gitignore`; secrets do CI no GitHub Secrets. Valores de `--dart-define` são compilados no APK e podem ser extraídos: aceitável para a chave Demo gratuita da CoinGecko, não para uma chave paga |
| Tráfego interceptado | Somente HTTPS (`network_security_config` sem texto puro; URL base validada) |
| MITM com CA confiável no aparelho | Certificate pinning na CoinGecko: só as raízes GTS Root R4 (atual), GTS Root R1 e ISRG Root X1 (reserva). Pinar a CA, e não o certificado folha, evita quebrar a cada renovação. Ligado por `PINNING_ENABLED` (o CI de prod usa `true`; um build local herda o valor do `.env.prod`) |
| Dados financeiros em repouso | SQLite cifrado (SQLite3MultipleCiphers) com chave de 256 bits gerada no primeiro uso e guardada no Keystore (`flutter_secure_storage`); `allowBackup=false` e `dataExtractionRules` excluindo backup na nuvem e transferência entre aparelhos. Se o arquivo não abrir com a chave, o banco é recriado e os dados voltam pela sincronização |
| Saldo visto por terceiros | Ocultar saldo persistido; exibir pede biometria ou credencial do aparelho; `FLAG_SECURE` no prod (sem captura nem prévia em "recentes") |
| Dados sensíveis em logs | Logger próprio: só método, caminho, status e duração no dev; no prod, Sentry com `sendDefaultPii: false` e um scrubber (eventos, breadcrumbs e spans de performance) que remove request, usuário, chaves sensíveis e query strings |
| Entrada maliciosa ou inválida | Busca sem caracteres de controle e com até 100 caracteres; período personalizado validado; id da rota validado por padrão antes de consultar o banco; `LIKE` escapado |
| Resposta adulterada ou quebrada | Parsing defensivo campo a campo; item inválido descartado |
| Engenharia reversa | Release com `--obfuscate --split-debug-info` e R8 |

## Alternativas consideradas
- **Pinning do certificado folha (SPKI):** mais restrito, mas quebraria o app a cada renovação do certificado da CoinGecko (poucos meses).
- **Banco sem criptografia:** mais simples e defensável com dados simulados, mas não refletiria um app financeiro real.

## Consequências
- Se a CoinGecko trocar de CA para uma fora da lista, as cotações param até uma nova versão (risco documentado no README). A CoinGecko fica atrás da Cloudflare, cujo certificado universal também pode ser emitido por outras autoridades (por exemplo, SSL.com); a lista de pins precisa acompanhar isso.
- Planejado para produção: detecção de root/jailbreak, Play Integrity, chave de assinatura no Play App Signing e rotação de pins por configuração remota.
