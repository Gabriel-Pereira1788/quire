# Architecture

Quire is a writing app for macOS and iOS/iPadOS. Platform-neutral logic lives in
the `QuireCore` Swift package; each app is a thin shell that wires modules together.
Files stay under 200 lines.

## Layout

```
Packages/QuireCore/        SPM package, one library per module
  QuireDomain              Models and storage contracts (DocumentStoring, ConversationStoring)
  QuireDesignTokens        Colors, spacing, type: SwiftUI only, no AppKit/UIKit
  QuireReview              WordDiff (pure)
  QuireAI                  AIProvider adapters, prompts, adapter factory
  QuirePersistence         File repositories and Keychain
  QuireEditor              Markdown styler and editor theme (AppKit and UIKit)
  QuireDocuments           Library view model
  QuireAssistant           Conversation view model, SelectionAction
  QuireSettings            Settings view model and persisted AI settings

Sources/Quire/             macOS app: SwiftUI + AppKit views, AppCoordinator
Sources/QuireiOS/          iOS/iPadOS app: UIKit in View Code, coordinators
Tests/                     App tests; package tests live beside each module
```

## Rules

1. **Dependencies point down.** Domain depends on nothing; apps depend on modules,
   never the reverse. The compiler enforces it through the package targets.
2. **View models do no I/O.** They receive `DocumentStoring`, `ConversationStoring`
   and `AIConfiguration` through their initializers. Apps pick the real ones.
3. **AI is swappable through one seam**: `AIProvider`. `AIAdapterFactory` picks the
   adapter from `AIConfiguration`, falling back to `DemoProvider`.
4. **Errors are typed and visible.** Storage failures surface as `StorageError`;
   a corrupt conversation is copied to `.corrupt` before it can be overwritten.
5. **Design tokens are domain-blind.** Platform text colors and fonts for the editor
   are built from them in `QuireEditor`.
6. **Tests inject, never reach out.** No test touches `UserDefaults.standard`,
   the Keychain, the disk outside a temp directory, or the network.

## iOS app

See [ADR 0001](docs/adr/0001-ios-app.md). In short: UIKit in View Code, one coordinator
owning a `UISplitViewController`, MVVM-C for library, assistant and settings, MVC for the
editor. UI tests launch with `-uitesting` (isolated storage, demo mode).

## Project generation

`Quire.xcodeproj` is generated from [`project.yml`](project.yml) with
[XcodeGen](https://github.com/yonaskolb/XcodeGen) and committed. After editing
`project.yml`, run `xcodegen generate`. Schemes: `Quire` (macOS) and `QuireiOS`.

## Quality

SwiftLint (`.swiftlint.yml`) with limits from the style rules. Existing warnings are in
`.swiftlint.baseline.json`, so `swiftlint lint --baseline .swiftlint.baseline.json --strict`
fails only on new ones.
