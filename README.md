# Quire — macOS writing & thinking assistant (MVP)

A native SwiftUI + AppKit writing app: a Markdown editor, a document library, and a contextual
AI assistant that helps you think without rewriting you. Design reference: the "Quire" Design
canvas (main window, review sheet, first launch, design system).

## Run

Native Xcode project (not SwiftPM) — requires macOS 26+ and Xcode 26+ (Swift 6.0). The
deployment target tracks the `FoundationModels` framework used by the on-device AI engine;
see [ARCHITECTURE.md](ARCHITECTURE.md) for the module layout and the AI adapter seam.

```sh
open Quire.xcodeproj           # ⌘R to run, ⌘U to run QuireTests
```

The App Sandbox entitlement is on (`Sources/Quire/Quire.entitlements`, with network-client
and user-selected-file access) — this app is meant to ship through the Mac App Store.
Signing is set to Automatic; pick your Team in the Quire target's **Signing & Capabilities**
tab, and set a real bundle identifier before archiving (`com.quire.Quire` is a placeholder).
To set the OpenRouter key without touching Settings UI: **Product → Scheme → Edit Scheme…
→ Run → Arguments → Environment Variables** → add `OPENROUTER_API_KEY`.

The project is generated from [`project.yml`](project.yml) via
[XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`). `Quire.xcodeproj`
is committed so cloning + opening works without XcodeGen installed; after editing
`project.yml` (new target, new build setting), regenerate with `xcodegen generate`.

Three AI engines, switchable in **Settings (⌘,)**: **Online** (OpenRouter, needs an API
key), **On-device** (Apple Intelligence via `FoundationModels`, needs a supported Mac
with Apple Intelligence turned on), and **Demo**. **Automatic** (default) prefers
Online when a key is set, falls back to On-device, then Demo. Demo mode is clearly
labelled in the assistant header, in every sample reply and in the review sheet; its
"Improve" does a local mechanical cleanup only (spacing, filler words, capitalization).
The OpenRouter API key is stored in the Keychain; the model is configurable
(default `openrouter/auto`, lets OpenRouter pick — set e.g. `anthropic/claude-sonnet-4.5`
to pin one).

## Architecture

MVVM, modular by domain — see [ARCHITECTURE.md](ARCHITECTURE.md) for the full contract.

```
Sources/Quire/           macOS app (SwiftUI + AppKit views)
  App/                   AppCoordinator · QuireApp · ContentView · WindowChrome
  Library · Editor · Assistant · Review · Settings    one folder per feature
  Support/               generic components (buttons, banners, search field)
Sources/QuireiOS/        iOS/iPadOS app (UIKit, View Code) — same feature folders
Packages/QuireCore/      shared core: domain, AI providers, assistant, persistence,
                         editor styling, diff, settings, design tokens
```

- **Documents** live in `~/Library/Application Support/Quire/Documents/` as plain `.md` files.
  Conversations sit beside them as `<uuid>.chat.json`. Delete moves files to the Trash.
- **Editor**: the text storage is always literal Markdown. Styling changes attributes only:
  syntax marks are dimmed and heading/list marks hang into the margin. The measure is capped at
  about 68ch and centered at any width.
- **Never auto-edits**: AI output becomes a `Proposal`. It is applied only from the review sheet,
  through `NSTextView.shouldChangeText/didChangeText`, so it's a single **⌘Z**. If the passage
  changed in the meantime, Quire finds it again or refuses and leaves the text alone.
- **Prompts** (`Packages/QuireCore/Sources/QuireAI/Prompts.swift`) hold the product rules: preserve intent, label new ideas,
  prefer questions to rewrites.

## Shortcuts

| Action | Keys |
|---|---|
| New document | ⌘N |
| Search documents | ⇧⌘F |
| Move to Trash | ⌘⌫ |
| Toggle sidebar / assistant | ⌃⌘S / ⌥⌘0 |
| Improve · Develop · Discuss · Compare | ⌥⌘I · ⌥⌘D · ⌥⌘J · ⌥⌘R |
| Ask assistant / Stop response | ⌥⌘K / ⌘. |
| Send message · Apply change · Discard | ↩ · ⌘↩ · esc |

AI actions are also in the editor's right-click menu and in the floating bar that appears when you select text.

## Trade-offs and what's left

- Builds and tests clean under `xcodebuild -scheme Quire build` / `xcodebuild -scheme Quire
  test` (Xcode 26.5, Swift 6.0, macOS 26 SDK) as of this migration to a native Xcode project;
  `FoundationModelsProvider` is exercised for compilation and availability-gating only —
  actual on-device generation needs a physical Mac with Apple Intelligence enabled.
- Restyling re-parses the whole document on each edit. That's fine for essays; long books would
  want incremental, paragraph-scoped styling.
- Only the dark appearance is tuned (`.preferredColorScheme(.dark)`). Light tokens mirror the
  same roles but haven't been built yet.
- The sidebar uses a native `List` to get keyboard navigation for free, so the selection highlight
  follows the system style rather than exactly matching the design's row color.
- The title is a separate field above the body, not inside the scroll view, so it doesn't scroll
  with long documents.
- Responses aren't streamed: replies appear whole, behind a thinking indicator with a Stop button.
- There's no version history beyond undo. The review sheet's note about it is the design's intent.

## Build and test

```
bundle install
bundle exec fastlane ci      # lint, project check, package, Mac and iOS tests
bundle exec fastlane mac     # one at a time: lint | verify_project | core | mac | ios
bundle exec fastlane beta    # iOS to TestFlight (needs a developer account, see docs/adr/0002-ci-cd.md)
```

Requires Xcode, XcodeGen and SwiftLint (`brew install xcodegen swiftlint`).

