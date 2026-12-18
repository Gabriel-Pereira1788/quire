# ADR 0008: Claude Code como motor do assistente (macOS) e fim do App Sandbox

Status: aceita (macOS; no iOS não existe Claude Code)

## Contexto

Pedido: o assistente do Quire deve poder usar o Claude Code já instalado no Mac, com o
login e o plano da própria pessoa, escolhendo nos Ajustes qual `claude` usar (há mais de
um na máquina), e mostrar no painel um anel com quanto ainda resta da sessão.

O app rodava no App Sandbox. Um processo filho herda o sandbox: o `claude` não consegue
ler `~/.claude*` nem as credenciais que guarda no Keychain, então não funciona. Foi
considerado abrir o Claude Code no Terminal (fora do sandbox) e observar os arquivos; a
pessoa preferiu tirar o sandbox e usar o Claude dentro do próprio assistente.

## Decisão

- **Sem App Sandbox no macOS** (`project.yml` → `Quire.entitlements`). O Mac app passa a
  ser distribuído fora da Mac App Store (Developer ID + notarização).
- **`LegacyContainerMigration`** copia, uma vez, a biblioteca e as preferências que ficaram
  em `~/Library/Containers/com.quire.Quire` para o `~/Library` real. Copia, não move: o
  container fica como backup. Não sobrescreve uma biblioteca que já exista no destino.
- **`ClaudeCodeProvider`** (`QuireAI`, só macOS) é mais um `AIProvider`. Cada pedido é um
  `claude -p --output-format stream-json --verbose` com:
  - `--tools ""`: o Claude só responde; não lê nem altera arquivos. Edições continuam
    voltando como texto e virando propostas revisáveis, como em qualquer motor;
  - `--system-prompt` com os prompts do Quire, no lugar do prompt de programação;
  - `--setting-sources ""`, diretório temporário e `--no-session-persistence`: hooks,
    status line e projetos do usuário não interferem, e as execuções não poluem o
    `claude --resume`;
  - o histórico vai como transcrição no stdin (o `-p` aceita um prompt só).
- **Qual `claude`**: caminho do executável + pasta de configuração opcional
  (`CLAUDE_CONFIG_DIR`, que escolhe a conta — o alias `claude-personal` não existe para um
  app). "Testar" roda `claude auth status` e mostra a conta e o plano.
- **Automático** prefere o Claude Code quando o caminho está configurado e é executável.
- **O anel** lê o `rate_limit_event` do stream (`unifiedWindows.five_hour.utilization`) e
  mostra quanto resta da sessão de 5 h; o tooltip traz a renovação, a semana, o contexto
  do último pedido e o modelo. Isso chega por `AIUsageReporting`, um protocolo opcional:
  motores que não relatam uso simplesmente não mostram o anel.

## Consequências

- Usa a assinatura da pessoa, sem chave de API; cada resposta consome o plano dela.
- Sem sandbox, o app tem o mesmo acesso a arquivos que qualquer app comum; o Claude, por
  rodar sem ferramentas, continua sem acesso a nada além do texto enviado.
- A chave do OpenRouter salva pela versão com sandbox pode não ser legível pela nova
  versão; basta salvá-la de novo nos Ajustes.
- O `stream-json` não é uma API estável: `ClaudeCodeStream` ignora o que não entende, e
  sem dados de uso o anel some em vez de mostrar algo errado.
