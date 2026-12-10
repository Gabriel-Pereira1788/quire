# ADR 0001: App iOS com núcleo compartilhado

Status: aceita

## Contexto

O Quire nasceu como app de macOS. Queremos um app iOS/iPadOS que reaproveite a lógica
sem copiá-la, em UIKit com View Code.

## Decisão

- **Núcleo em pacote SPM** (`QuireCore`), um target por módulo. Os dois apps consomem
  os mesmos view models, repositórios, provedores de IA e estilizador de Markdown.
- **UIKit em View Code**, sem storyboards, com Auto Layout por anchors. `UISplitViewController`
  adapta o layout: duas colunas no iPad, pilha no iPhone.
- **Arquitetura por feature**
  - Library, Assistant e Settings: MVVM-C. O view model compartilhado guarda a regra; o
    coordenador cuida da navegação.
  - Editor: MVC. O `UITextView` já mantém o estado do texto; mais camadas só atrapalhariam.
- **VIP e VIPER não foram usados.** Os view models compartilhados já concentram a lógica, e
  um Interactor/Presenter duplicaria esse trabalho. Reavaliar se uma feature nova precisar
  de fluxo com vários passos.
- **iOS mínimo 26**, igual ao macOS, para usar `FoundationModels` sem checagens de versão.
- **Claro e escuro**, como no macOS, a partir dos mesmos tokens de design, testados contra AA.

## Consequências

- Corrigir um bug no núcleo corrige as duas plataformas (o bug do itálico em `**negrito**`
  foi achado no iOS e corrigido no estilizador compartilhado).
- Código específico de plataforma fica pequeno: views, coordenadores e o editor.
- Dynamic Type vale para a interface em UIKit, mas não para o texto do editor.
