# ADR 0010: O iPhone usa o Claude Code do Mac por um relay cifrado

Status: aceita

## Contexto

Pedido: o assistente do iPhone deve responder com a assinatura do Claude, como o do Mac
(ADR 0008). O iPhone não roda o `claude`, e a política da Anthropic proíbe extrair o token
OAuth da assinatura para outro aparelho ou servidor, ou intermediar requisições com ele.
O que é permitido — e é como T3 Code, Orca e o Remote Control da própria Anthropic fazem —
é o celular ser só uma interface remota para o `claude` original rodando no computador da
pessoa, logado por ela.

## Decisão

- **Quem roda o Claude é sempre o Mac.** O `quire-api` vira caixa de correio
  (ADR-0004 do `quire-api`): o Mac mantém um WebSocket em `/v1/hosts/connect`; o iPhone faz
  `POST /v1/assistant/requests` e ouve a resposta no mesmo request, em Server-Sent Events.
  Nada vai para o banco.
- **Cifra de ponta a ponta** (`RelayCipher`): AES-GCM com chave HKDF-SHA256 derivada da
  chave da conta do iCloud (ADR 0009). O servidor guarda só o SHA-256 dessa chave, então
  repassa a cifra sem lê-la. O tipo da mensagem (`request`, `reply`, `failure`, `usage`) entra
  como dado autenticado. O pedido leva `id` e `sentAt`: o Mac recusa repetido ou antigo, e a
  resposta ecoa o `id`, então o servidor não troca respostas entre perguntas.
- **`QuireRelay`** (novo módulo): `RelayHost` (Mac: conecta, reconecta com backoff, responde
  e cancela) e `RemoteClaudeProvider` (iPhone: um `AIUsageReporting` como qualquer outro).
  A sessão é a mesma do sync (`SessionTokens`, extraído do `SyncEngine`).
- **Motor:** no iOS, `.claudeCode` passa a ser "Claude Code do Mac". O Automático tenta o
  Mac primeiro e, se ele não responde (`AIError.unavailable`), cai na chave ou na IA do
  aparelho (`FallbackProvider`) — nunca no modo demonstração em silêncio.
- **Mac:** Ajustes → iPhone liga ou desliga o atendimento (ligado por padrão). O pedido usa
  o `claude` e o `CLAUDE_CONFIG_DIR` de Ajustes, lidos a cada pedido. O uso do plano vai
  cifrado ao iPhone, que mostra o mesmo anel na barra do assistente.
- **Cancelar no iPhone mata o `claude` no Mac:** fechar o stream faz o servidor mandar
  `cancel`, e o `ClaudeCodeProvider` encerra o processo quando a Task é cancelada.

## Consequências

- O Mac precisa estar ligado, com o Quire aberto e na mesma conta do iCloud.
- O servidor tem uma instância só; com mais de uma, o registro de Macs vai para um pub/sub.
- A resposta chega inteira, não em partes: o `ClaudeCodeProvider` ainda não repassa o
  texto parcial. O protocolo já tem `chunk` para quando repassar.
