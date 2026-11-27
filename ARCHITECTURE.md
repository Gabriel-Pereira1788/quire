# Architecture

Quire is a native SwiftUI + AppKit macOS app structured as **MVVM, modular by
domain**. This document is the contract: read it before adding a file.

## Layout

```
Sources/Quire/
  Modules/              One folder per domain entity. Nothing outside Modules/
                         imports a specific module's Views or ViewModels.
    Document/
      Models/            DocumentMeta, SaveState — plain value types, no I/O.
      ViewModels/        DocumentListViewModel — @MainActor ObservableObject,
                         owns presentation state, delegates I/O to Infra/Persistence.
      Views/             LibrarySidebar, DocumentRow.
    Editor/
      Models/            EditorSelection, SelectionAction.
      ViewModels/        EditorViewModel — holds a weak NSTextView handle so
                         AI-approved edits apply through the text system (undoable ⌘Z).
      Views/             EditorView, MarkdownTextView (NSViewRepresentable bridge).
      Support/           MarkdownStyler (AppKit text-attribute styling, no state).
    Assistant/
      Models/            ChatMessage, Proposal, IntentKind.
      ViewModels/        AssistantViewModel — conversation state, talks to
                         Infra/AI through the AIProvider protocol only.
      Views/              AssistantPanel, IntentTag.
    Review/
      Support/           WordDiff (pure LCS diff algorithm).
      Views/             CompareSheet.
    Settings/
      ViewModels/        SettingsViewModel — drafts AISettings changes.
      Views/             SettingsView.

  Infra/                 Adapters: the only layer allowed to touch disk,
                         network, Keychain, or a concrete AI SDK.
    Persistence/         DocumentRepository, ConversationRepository — pure
                         I/O structs, no @Published state.
    AI/                  AIProvider protocol (the swap point) + adapters:
                         OpenRouterProvider (online), FoundationModelsProvider
                         (on-device, Apple Intelligence), DemoProvider
                         (offline fallback) + AIAdapterFactory (picks one from
                         AISettings.engine) + Prompts (product rules).
    Keychain/            Keychain — Security.framework wrapper.

  App/                   AppCoordinator (cross-module orchestration) +
                         QuireApp/ContentView (scene, shortcuts, wiring).
  DesignSystem/           Tokens (Q.Color/Font/Space/...) + fully generic
                         components (QButtonStyle, QBanner, Hairline, ...).
                         Never imports a module; never carries domain types.
  Support/               TextMetrics — small utilities with no owner module.
```

## Rules

1. **A module never imports another module's `Views/` or `ViewModels/`.**
   Cross-module coordination goes through `AppCoordinator` only — it is the
   one type permitted to know about `DocumentListViewModel`, `AssistantViewModel`
   and `EditorViewModel` at once. This is folder-convention, not a compiler
   boundary (single Xcode target) — enforce it in review.
2. **ViewModels don't do I/O.** File access, JSON encode/decode, Keychain and
   network calls live in `Infra/`. `DocumentListViewModel`/`AssistantViewModel`
   hold `@Published` state and delegate to `DocumentRepository`/`ConversationRepository`.
3. **DesignSystem is domain-blind.** It only knows tokens and generic shapes.
   A domain-flavored view (e.g. `IntentTag`, styled per `Proposal.intent`)
   lives in the owning module's `Views/`, not in `DesignSystem/`.
4. **AI is swappable through one seam.** Everything above `Infra/AI/AIProvider`
   (prompts, conversation state, UI) only ever sees the protocol:
   ```swift
   protocol AIProvider: Sendable {
       var isDemo: Bool { get }
       var displayName: String { get }
       func complete(system: String, messages: [AIMessage]) async throws -> String
   }
   ```
   `AIAdapterFactory.make()` picks the concrete adapter from `AISettings.engine`
   (`.automatic` / `.online` / `.onDevice` / `.demo`), falling back honestly to
   `DemoProvider` when nothing else is available. Add a new engine (e.g. a
   different on-device runtime) by writing one more `AIProvider` conformance
   in `Infra/AI/` and a branch in the factory — no module changes.
5. **A known, deliberate exception:** `EditorViewModel` holds `weak var textView:
   QuireTextView?` — a ViewModel referencing a concrete AppKit view type. This
   is required so AI-approved edits go through `NSTextView.shouldChangeText` /
   `didChangeText`, which is what makes Apply a single ⌘Z. Don't "fix" this by
   routing text mutation through a string binding — that would break undo.

## On-device AI (Apple Intelligence)

`FoundationModelsProvider` wraps `FoundationModels.LanguageModelSession` and
requires **macOS 26+** (`@available(macOS 26.0, *)`, matching the SDK that
ships `LanguageModelSession.respond(to:) -> Response<String>`) and a device
with Apple Intelligence enabled. `AIAdapterFactory.isOnDeviceAvailable` and
`SystemLanguageModel.default.availability` gate every use; when unavailable
the factory falls back to `DemoProvider`, never crashes. This is why
`project.yml` targets `deploymentTarget.macOS: "26.0"` — bumped from the previous `.v14`
SwiftPM package — and the generated `Quire.xcodeproj` carries `MACOSX_DEPLOYMENT_TARGET = 26.0`.

## Why modules, not separate Xcode targets

Module boundaries are folders, not separate Xcode targets/frameworks. For this app's
size (~30 files) that trades compiler-enforced isolation for zero build friction and no
extra scheme/framework-embedding churn. Revisit if a module threatens to leak
implementation details across the folder boundary repeatedly in review — that's the
signal to promote it to a real target (also means promoting `project.yml` to declare it).

## Project generation

`Quire.xcodeproj` is generated from [`project.yml`](project.yml) by
[XcodeGen](https://github.com/yonaskolb/XcodeGen), not written by hand and not a
SwiftPM-wrapped package — it's a first-class Application target with Info.plist,
Assets.xcassets (`AppIcon`, `AccentColor`), entitlements, and code signing, the
prerequisites for Mac App Store distribution. The `.xcodeproj` is committed (so cloning
and opening in Xcode works without XcodeGen installed); after editing `project.yml`,
regenerate with `xcodegen generate`.
