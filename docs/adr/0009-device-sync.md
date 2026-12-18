# ADR 0009: Sincronização entre Mac e iPhone pela conta iCloud, sem login

Status: aceita

## Contexto

Pedido: os textos e as pastas do Mac e do iPhone devem ser os mesmos, guardados também no
banco do `quire-api`, ligando os aparelhos pela conta Apple que eles já compartilham — sem
tela de login. E sem perder nada do que já existe em cada aparelho.

O `quire-api` já trocava um segredo da conta (`accountKey`) por um token de sessão. O
`userRecordID` do CloudKit identifica a pessoa sem nenhuma tela, mas não é secreto: usá-lo
como credencial deixaria qualquer um que o soubesse ler os textos.

## Decisão

- **A identidade é um segredo aleatório guardado no banco privado do CloudKit**
  (`CloudKitAccountKeyStore`, container `iCloud.com.quire.shared`, time `HDY45LN42J`). Só o
  Apple ID dono lê esse banco. O primeiro aparelho cria o registro com
  `.ifServerRecordUnchanged` ("criar só se não existir"); se dois aparelhos abrirem ao mesmo
  tempo, o perdedor recebe `serverRecordChanged` e usa a chave do vencedor — uma conta só.
  O iCloud Keychain sozinho não dá essa garantia. Uma cópia no Keychain local mantém o sync
  funcionando sem rede para o CloudKit.
- **Desenvolvimento:** `QUIRE_ACCOUNT_KEY` no ambiente (esquema do Xcode) substitui o
  CloudKit, para testar contra um `quire-api` local antes do provisionamento.
- **`quire-api`:** migração `002_folders` — tabela `folders` com o mesmo contrato dos
  documentos (`version` otimista, `seq` ordenado, tombstone) e `documents.folder_id`
  (`NULL` = raiz, sem chave estrangeira, porque pastas e documentos chegam em ordens
  diferentes).
- **`QuireSync`** (novo módulo): `SyncAPIClient`, `SyncEngine`, `SyncController`,
  `SyncState` (`sync.json` ao lado dos documentos) e `LibraryBackup`.
- **Regras para não perder nada:**
  - o disco continua sendo a fonte da verdade; o servidor é uma segunda cópia;
  - antes da primeira sincronização, a biblioteca inteira é copiada para
    `Quire/Backups/antes-do-sync-<data>/`;
  - a primeira sincronização só soma: cada item sobe com o próprio UUID e os do outro
    aparelho descem;
  - uma mudança remota só substitui um texto local que não mudou desde a última
    sincronização. Se os dois mudaram, o texto local vira uma cópia
    ("… (cópia deste iPhone)") e o remoto ocupa o lugar original — os dois sobrevivem;
  - exclusões não se propagam ainda: apagar fica no aparelho onde aconteceu. Um texto
    apagado em outro aparelho e editado aqui volta no servidor;
  - nomes de pasta: a última escrita vence.
- **Quando sincroniza:** ao abrir, ao voltar para o app, 5 s depois de parar de editar, a
  cada minuto e em "Sincronizar agora". Desligado por padrão; liga-se em Ajustes, só com um
  botão.
- **Servidor:** não é um ajuste do usuário. Vem do build: a configuração
  `QUIRE_SYNC_SERVER_URL` no `project.yml` vira a chave `QuireSyncServerURL` do Info.plist.
  Em desenvolvimento, a variável de ambiente `QUIRE_SYNC_URL` no esquema do Xcode tem
  prioridade.

## Consequências

- Nenhuma tela de login. Precisa do iCloud ligado nos dois aparelhos, na mesma conta.
- Exige o container `iCloud.com.quire.shared` e a capacidade de iCloud (CloudKit) nos App
  IDs `com.quire.Quire` e `com.quire.QuireiOS` do time `HDY45LN42J`; no Mac, um perfil de
  provisionamento Developer ID (o app está fora da Mac App Store, ADR 0008).
- Os testes de CI rodam com `CODE_SIGNING_ALLOWED=NO`, para não exigir perfis.
- O iPhone precisa alcançar o servidor: `localhost` só serve no simulador. Para uso real, o
  `quire-api` precisa estar hospedado com HTTPS (o app aceita `http` apenas na rede local).
- Ainda não sincroniza: conversas do assistente, exclusões, tempo real (push).
