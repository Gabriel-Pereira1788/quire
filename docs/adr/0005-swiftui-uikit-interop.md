# ADR 0005: SwiftUI dentro da pilha UIKit do iOS, via `UIHostingController`

Status: aceita

## Contexto

O app iOS é 100% UIKit View Code (MVVM-C), sem nenhuma view SwiftUI — diferente do app
macOS, que é inteiramente SwiftUI. A tela de Ajustes (`SettingsViewController`,
`UITableViewController`) duplicava manualmente, em UIKit, a mesma estrutura que
`Sources/Quire/Settings/SettingsView.swift` já expressa em SwiftUI para o Mac: seções
de motor de IA, campo de modelo, campo de chave. As duas já compartilhavam o mesmo
`SettingsViewModel` (`QuireSettings`, `ObservableObject` com `@Published`) — só a
camada de apresentação divergia por plataforma.

## Decisão

- **Nova `Sources/QuireiOS/Settings/SettingsView.swift`**, em SwiftUI, usando o mesmo
  `SettingsViewModel` injetado (não um `@StateObject` próprio — a instância é criada
  pelo coordinator, como antes, para que `onDone` possa continuar disparando
  `reloadProvider()` depois do save).
- **Hospedada via `UIHostingController` direto no coordinator**
  (`AppCoordinator+Library.swift`, `libraryDidRequestSettings`), dentro do mesmo
  `UINavigationController` que já envolvia a tela antiga — a pilha de navegação, o
  `presenter.present(…)` e o fluxo de dismissal continuam 100% UIKit; só o conteúdo da
  tela virou SwiftUI.
- **Cutover limpo**: `SettingsViewController.swift` e `TextFieldCell.swift` (usado só
  por ele) foram apagados, não deixados como código morto ao lado do novo caminho.
  Confirmado que nenhum teste ou outra view referenciava os dois antes de remover.
- Os identificadores de acessibilidade usados por teste (`settings.model`,
  `settings.key`, `library.settings`) foram preservados nos mesmos nomes — nenhuma
  mudança de contrato externo, só de implementação.

## Prova

- `test_settings_opensSwiftUISheetAndSavesModelName` (nova, `QuireiOSUITests`): toca o
  botão UIKit `library.settings`, espera o campo SwiftUI `settings.model` aparecer,
  digita um nome de modelo, toca "Concluir" (toolbar SwiftUI), confirma que volta à
  tela de biblioteca. Screenshot anexado ao resultado do teste confirma visualmente a
  tela renderizada com dados reais (seção "Motor de IA" com os 4 motores, "Modo
  demonstração" marcado, campo de modelo preenchido).
- Suíte completa do scheme `QuireiOS` depois do cutover: 36 testes unitários/snapshot
  (0 falhas) + 8 testes de UI, incluindo o novo (0 falhas).
- `swiftlint lint --baseline`: nenhuma violação nova.
- Build dos dois schemes (`Quire` macOS, `QuireiOS`): `BUILD SUCCEEDED`.

## Consequências

- As duas plataformas agora têm telas de Ajustes com estrutura visual parecida mas
  independentes (`Sources/Quire/Settings/SettingsView.swift` para macOS,
  `Sources/QuireiOS/Settings/SettingsView.swift` para iOS) — não extraímos uma view
  compartilhada num módulo comum porque a de macOS depende de `AppCoordinator`
  (`EnvironmentObject`, tipo específico do app Mac) e de larguras/paddings fixos para
  janela; forçar uma abstração comum agora seria generalizar sem um segundo caso de
  uso real pressionando por isso. Reavaliar se uma terceira tela precisar do mesmo
  padrão.
- Qualquer tela nova e simples de formulário no iOS (texto, picker, toggle, sem gesto
  customizado nem performance crítica de lista grande) é candidata a SwiftUI hospedada
  do mesmo jeito — não precisa reescrever em UIKit só por convenção.
