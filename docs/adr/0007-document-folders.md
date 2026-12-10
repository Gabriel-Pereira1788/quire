# ADR 0007: Pastas de documentos (macOS)

Status: aceita (macOS; iOS fica para uma segunda etapa, por decisão explícita)

## Contexto

A biblioteca sempre foi uma lista plana (`DocumentListViewModel.documents`), sem
agrupamento. Pedido: organizar documentos em pastas ("Poemas", "Ensaios"), mover por
arrastar — entre pastas e para fora delas —, com um ícone de pasta parecido com o de
uma IDE, **sem perder nenhum documento existente**.

No disco, hoje: `index.json` é um array plano de `DocumentMeta`; cada corpo vive solto
em `<diretório>/<uuid>.md`. Não existe hierarquia de diretórios — boa notícia, porque
dá pra resolver pastas como metadado puro, sem mover um único arquivo.

## Decisão

- **Pastas são só um nível** (decisão do usuário) — sem pasta dentro de pasta.
- **`Folder`** (`QuireDomain`, novo): `id`, `name`, `created`. **`DocumentMeta.folderID:
  UUID?`** (novo, `nil` = raiz) — campo opcional, então o `Codable` sintetizado do Swift
  já faz `decodeIfPresent` sozinho: um `index.json` salvo antes desta decisão decodifica
  `folderID` como `nil` automaticamente, **sem nenhuma migração, sem tocar em um byte
  dos arquivos `.md` existentes**.
- **`folders.json`** ao lado de `index.json`, mesmo padrão de `loadIndex`/`saveIndex`
  (arquivo ausente = lista vazia) — zero mudança de layout para quem já tinha a
  biblioteca sem pastas.
- **`DocumentListViewModel`**: `folders`, `createFolder`, `renameFolder`, `move(_:to:)`,
  `deleteFolder` — **apagar uma pasta nunca apaga os documentos dentro dela**; eles
  voltam para a raiz (`folderID = nil`). Confirmado explicitamente com o usuário antes
  de implementar: só `delete(_ id:)`, chamado por documento, apaga algo.
- **macOS primeiro** (decisão do usuário) — iOS fica para uma etapa seguinte.
  `LibrarySidebar` mostra cada pasta como uma seção recolhível (`FolderRow`: chevron +
  `folder.fill`, mesmo idioma visual do navigator de uma IDE), documentos sem pasta
  soltos abaixo. Busca ignora a árvore de pastas e mostra resultado plano — é o
  comportamento de busca que já existia, sem mudança.
- **Arrastar e soltar via `Transferable`**: `.draggable(doc.id.uuidString)` em cada
  linha, `.dropDestination(for: String.self)` em cada cabeçalho de pasta e na seção
  raiz — cobre os dois sentidos pedidos (pasta → pasta, fora de pasta → pasta, pasta →
  fora). Usei `String` (o UUID como texto), não um `Transferable` customizado: evita
  registrar um `UTType` novo só para isto.
- **Recolher/expandir não é persistido** entre aberturas do app — estado de sessão, não
  de arquivo. Revisitar se virar um pedido de verdade.

## Prova

- **Backward-compatibility do decode confirmada por teste**:
  `test_loadIndex_whenDocumentPredatesFolders_decodesFolderIDAsNil` escreve um
  `index.json` manualmente, no formato de antes desta decisão (sem a chave
  `folderID`), e confirma que `loadIndex()` decodifica normalmente com `folderID ==
  nil` — a prova direta de "não perde documento nenhum".
- **Segurança de `deleteFolder` confirmada por teste**:
  `test_deleteFolder_neverDeletesItsDocuments_movesThemToRoot` apaga uma pasta com um
  documento dentro e confirma que o documento continua existindo (`store.removed`
  continua vazio) e volta para a raiz.
- Suíte inteira do `QuireCore` sob `swift test --parallel --sanitize=thread`: 186/186
  (8 testes novos: 5 de `DocumentListViewModel`, 3 de `DocumentRepository`).
- Suíte do `QuireiOSTests` (iOS não muda de comportamento, só compartilha o modelo):
  36/36 inalterados.
- `swiftlint lint --baseline`: nenhuma violação nova.
- Build dos dois schemes (`Quire` macOS, `QuireiOS`): `BUILD SUCCEEDED`.
- **Limite desta prova**: o ambiente onde isto foi implementado não tem servidor de
  tela (`screencapture` falha com "could not create image from display", mesmo
  resultado da tentativa de abrir o Simulator via `osascript`/System Events) — não deu
  para tirar um screenshot real da árvore de pastas renderizada nem testar o
  arrastar-e-soltar manualmente. A revisão de código (estrutura da view, condicionais
  de estado) foi cuidadosa, mas a verificação visual real — a seção fica igual a antes
  quando não há pastas, o ícone de pasta, o drop funcionando de fato — fica pendente de
  um ambiente com tela.

## Consequências

- Cobertura visual real (snapshot testing de `FolderRow`/`LibrarySidebar`, ou execução
  manual numa máquina com tela) é o próximo passo antes de considerar isto totalmente
  fechado — item explicitamente sinalizado acima, não escondido.
- iOS ainda não tem pastas: a biblioteca do iPhone/iPad continua mostrando todos os
  documentos juntos, inclusive os que uma pessoa organizou em pastas no Mac (o campo
  existe e é respeitado na gravação, só não há UI iOS lendo ou escrevendo
  `folderID` ainda). Não há perda de dado — só uma etapa visual pendente, como combinado.
- Qualquer código que cria um `DocumentMeta` sem passar `folderID` continua
  compilando (default `nil`) — nenhum call site existente precisou mudar.
