# ADR 0004: Snapshot testing para views UIKit do iOS

Status: aceita

## Contexto

O app iOS é 100% UIKit View Code (MVVM-C, sem SwiftUI). Até esta decisão, a cobertura
de teste das views em si era zero — `QuireiOSTests` cobria apenas view models, diffing
(`DiffRendererTests`, lógica de `NSAttributedString`), sugestões e ambiente. Nenhum
teste verificava a aparência real renderizada de uma view: um refactor de layout, cor
ou fonte podia quebrar visualmente sem que nenhuma suíte acusasse.

Quatro views carregam a maior parte do risco visual do app: `DiffRenderer` (realce de
trocas — se quebra, o usuário não entende o que a IA mudou), `ProposalCardView` e
`MessageCell` (telas de Assistente, onde texto Markdown, cor e layout variam por
estado) e `FormattingBar` (barra fixa acima do teclado, altura intrínseca crítica).

## Decisão

- **`pointfreeco/swift-snapshot-testing` 1.19.7**, produto `SnapshotTesting` apenas (não
  `InlineSnapshotTesting` nem `SnapshotTestingCustomDump` — não precisamos de inline
  snapshots nem de diffing de valor via `CustomDump`; o produto `SnapshotTesting` puro
  não tem nenhuma dependência própria, então não traz `swift-syntax`/macros para dentro
  do grafo de build do app).
- **`Tests/QuireiOSTests/SnapshotTests.swift`**, uma suíte por view
  (`DiffRendererSnapshotTests`, `ProposalCardViewSnapshotTests`, `MessageCellSnapshotTests`,
  `FormattingBarSnapshotTests`), duas larguras fixas por view — `393pt` (iPhone 17
  retrato) e `744pt` (iPad 11" retrato, uma coluna de split view) — resolvidas via
  `CGSize` explícito passado para `.image(size:)`, não via rodar em dois simuladores
  diferentes: a largura é um parâmetro do teste, não do ambiente de execução.
- **Não rodamos a suíte em dois simuladores.** `.image()` usa a escala de tela do
  simulador hospedeiro (3x no iPhone 17, 2x num iPad); rodar o mesmo PNG de referência
  contra um simulador de escala diferente quebraria por mismatch de resolução, não por
  regressão real. A convenção existente do `Fastfile` já fixa um único simulador
  (`QUIRE_IOS_SIMULATOR`, hoje "iPhone 17") para toda a lane `ios` — as duas larguras
  cobrem os dois formatos de tela pedidos sem depender de qual simulador roda o teste.
  `DiffRenderer` e `FormattingBar` também não dependem de relógio/data, então não há
  necessidade de injetar um clock fixo para determinismo.
- **Referências de imagem (`__Snapshots__/`) ficam versionadas no git**, ao lado do
  arquivo de teste — convenção padrão da biblioteca, não exigem `.gitignore`.

## Prova

- Gravação inicial: cada um dos 8 testes falhou uma vez de propósito
  ("No reference was found on disk. Automatically recorded snapshot…"), gerando as 8
  referências em `Tests/QuireiOSTests/__Snapshots__/SnapshotTests/`. Conferidas
  visualmente — texto, cor e layout reais, nenhuma imagem em branco.
- Reexecução imediata, mesmo simulador: `36 tests, with 0 failures` — as 8 novas mais
  as 28 pré-existentes, suíte inteira verde e determinística contra a referência
  gravada.
- `swiftlint lint --baseline .swiftlint.baseline.json`: `SnapshotTests.swift` lintado
  sem violação nova; as 3 violações pré-existentes do pacote continuam as mesmas.
- Build completo de ambos os schemes (`Quire` macOS, `QuireiOS`) e suíte `QuireCore`
  inteira (175/175) sob `--sanitize=thread`: inalterados por esta mudança.

## Consequências

- **`@testable import Quire`, não `QuireiOS`.** O target Xcode se chama `QuireiOS`, mas
  `PRODUCT_NAME: Quire` (para casar `Quire.app` com o caminho de `TEST_HOST`) faz o
  nome do módulo Swift ser `Quire` — exatamente o que os testes pré-existentes já
  usavam. Confundir target name com module name aqui produz um erro enganoso do
  scanner de dependências do Clang no Xcode 26 ("Clang dependency scanning failure",
  sem mensagem útil) que parece um bug de toolchain mas é só o import errado.
- Toda view nova de peso visual real (não trivial) ganha par de snapshots nas mesmas
  duas larguras ao ser criada, não depois.
- Mudança de design intencional em qualquer uma das 4 views exige regravar a
  referência (apagar o PNG e deixar a suíte regravar, revisar a imagem nova, commitar)
  — é o comportamento esperado da ferramenta, não uma falha.
