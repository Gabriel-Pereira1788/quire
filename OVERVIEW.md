# Quire — Product & Technical Overview

Status: working **macOS and iOS/iPadOS** apps sharing one core. Written as a
self-contained brief for anyone (human or agent) picking up the project without
prior context.

## 1. What Quire is

Quire is a writing app, native on **macOS** and **iOS/iPadOS**: a Markdown editor, a
document library, and a contextual AI assistant that helps the author think without
rewriting them. Target distribution: Mac App Store (macOS) and TestFlight → App Store
(iOS).

Product thesis, in order of priority:
1. **The author's words are never touched without explicit approval.** AI never edits
   the document directly — every suggestion becomes a reviewable `Proposal`.
2. **The AI should help you think, not think for you.** Prompts (`QuireAI/Prompts.swift`)
   are written to prefer questions and observations over rewrites, and to explicitly
   label when a suggestion introduces a new idea vs. improves an existing one.
3. **Local-first.** Documents are plain `.md` files on disk. No login. Optional sync
   between Mac and iPhone through `quire-api`, keyed by the iCloud account both devices
   share (ADR 0009); the disk stays the source of truth. AI is optional — the app is
   fully usable with zero network access (Demo mode).

## 2. Features

Both apps share the same view models and domain logic (`Packages/QuireCore`); only the
view layer differs (SwiftUI + AppKit on macOS, UIKit View Code on iOS/iPadOS — ADR 0001).

### 2.1 Document Library
- List of documents, newest-modified first, with title + relative date + one-line
  snippet (first non-heading line, Markdown syntax stripped).
- Search filters by title or body content (⇧⌘F on macOS).
- Inline rename, delete → moves to the macOS Trash (recoverable from Finder) or is
  removed outright where the platform has no trash (iOS).
- New document creates an untitled `.md` and focuses the title field.
- iPad: `UISplitViewController` shows library + editor side by side; iPhone stacks them.

### 2.2 Markdown Editor
- Text storage is **always the literal Markdown** — styling only changes *attributes*,
  never characters, so what's on disk is exactly what the user typed. macOS uses
  `NSTextView` (TextKit 1) bridged into SwiftUI; iOS uses `UITextView` directly (MVC —
  ADR 0001 explicitly skips MVVM here since the text view already owns the text state).
- Live styling (shared styler, `QuireEditor`): headings, bold, italic, inline code,
  links, lists, blockquotes. Syntax marks are dimmed rather than hidden; heading/list
  markers hang into the left margin so the text column stays aligned.
- Centered, capped-width column (~68ch) that recenters on window/size-class change.
- Word count + autosave status (`Saved` / `Saving…` / `Couldn't save — Retry`).
  Autosave is debounced (600ms after last keystroke); flushes immediately on document
  switch, window close/background, or quit.
- Selecting text shows a floating action bar (Improve / Develop / Discuss / Compare) on
  macOS; iOS shows a `FormattingBar` above the keyboard.

### 2.3 AI Assistant
- Per-document conversation thread, persisted next to the document (`<uuid>.chat.json`),
  reloaded when you switch documents.
- Four selection-driven actions (macOS keyboard: ⌥⌘I / ⌥⌘D / ⌥⌘J / ⌥⌘R):
  - **Improve writing** — grammar/clarity/flow only, meaning preserved, result is a
    reviewable `Proposal`.
  - **Develop idea** — no rewrite; the assistant names the implicit gap in the
    reasoning, suggests ways to expand it, asks one clarifying question, labels any
    net-new idea explicitly.
  - **Discuss in assistant** — quotes the passage into the composer so you can ask
    anything about it.
  - **Compare changes…** — same as Improve, but opens the Compare sheet immediately
    once the suggestion resolves.
- Free-form chat composer, whole-document context sent with every question (passage
  quote attached when relevant).
- Every AI-produced message carries an explicit **intent tag**: *Improves wording* /
  *Reorders your idea* / *Introduces a new idea* / *Question for you* — so the author
  always knows whether something is their idea reworded or a new claim.
- On an AI or network failure, a friendly notice explains what happened (`AssistantNotice`
  on iOS, an inline banner on macOS) — never a silent failure, never a raw error string.

### 2.4 Review / Compare
- Word-level diff (`QuireReview`, LCS over word+whitespace tokens) between the original
  passage and the proposed revision — side-by-side or inline on macOS, a rendered diff
  (`DiffRenderer`) on iOS.
- "Edit before applying" switches to a free-text editor over the proposed text before
  committing.
- **Apply** on macOS writes through `NSTextView.shouldChangeText`/`didChangeText`, so
  it's a single **⌘Z** — never a second, app-specific undo mechanism. If the original
  passage changed since the suggestion was made, Quire re-locates it by exact text
  match; if that also fails, it refuses and leaves the document untouched.
- **Discard** marks the proposal discarded in the thread and returns focus to the editor.

### 2.5 Settings
- **AI engine** picker: Automatic / Claude Code (on iOS: the Mac's, ADR 0010) / Online (OpenRouter) /
  On-device (Apple Intelligence) / Demo mode — takes effect immediately, no separate save step.
- **Claude Code** section (macOS): path to the `claude` executable (typed, picked, or
  detected), optional config folder (`CLAUDE_CONFIG_DIR`, picks the account), and
  "Testar", which shows the logged-in account and plan. The assistant panel shows a ring
  with what's left of the plan's 5-hour session (ADR 0008).
- **iPhone** section (macOS): whether this Mac answers the iPhone's assistant with its
  Claude Code, through quire-api, end-to-end encrypted (ADR 0010).
- **OpenRouter** section: API key (Keychain, service `app.quire.openrouter`), model id
  (any OpenRouter slug, e.g. `anthropic/claude-sonnet-4.5`; default `openrouter/auto`
  lets OpenRouter's router pick). `OPENROUTER_API_KEY` env var overrides the stored key.
- Shared `SettingsViewModel` (`QuireSettings`); macOS hosts it in a SwiftUI `Form`,
  iOS today reimplements the same fields in UIKit (`SettingsViewController` +
  `TextFieldCell`) — collapsing that duplication by hosting the SwiftUI form inside
  the iOS app via `UIHostingController` is tracked work, not yet done.
- Everything here is one engine swap away from using a different AI vendor entirely —
  see §4.

## 3. Architecture

Full contract lives in [ARCHITECTURE.md](ARCHITECTURE.md); condensed map:

```
Packages/QuireCore/          SPM package, one library per module, shared by both apps
  QuireDomain                 models + storage contracts (DocumentStoring, ConversationStoring,
                               AIConfiguration) — depends on nothing
  QuireDesignTokens           colors, spacing, type — SwiftUI only, no AppKit/UIKit
  QuireReview                 WordDiff, LineDiff — pure algorithms
  QuireAI                     AIProvider adapters (OpenRouter/FoundationModels/Demo), Prompts,
                               AIAdapterFactory
  QuirePersistence            file repositories (DocumentRepository, ConversationRepository), Keychain
  QuireEditor                 Markdown styler + editor theme, AppKit and UIKit font/color bridging
  QuireDocuments               DocumentListViewModel
  QuireAssistant               AssistantViewModel, SelectionAction, Proposal editing
  QuireSettings                SettingsViewModel, persisted AIConfiguration

Sources/Quire/                macOS app — SwiftUI + AppKit views only, feature folders
                               (App/ Library/ Editor/ Assistant/ Review/ Settings/ Support/),
                               AppCoordinator is the only type that knows >1 feature
Sources/QuireiOS/              iOS/iPadOS app — UIKit in View Code, feature folders mirroring
                               the Mac app's, one coordinator per feature (MVVM-C) except the
                               editor (MVC — ADR 0001)
Tests/                        app-level tests; package tests live beside each QuireCore module
```

Rules (§ numbers match [ARCHITECTURE.md](ARCHITECTURE.md)): dependencies point down and
the compiler enforces it through package targets (unlike the macOS-only, single-target
era of this project, module boundaries here are real, not folder convention); view
models take their storage/AI dependencies through their initializers and never do I/O
themselves; AI is swappable through the one `AIProvider` seam; storage failures are a
typed `StorageError`, never a raw `Foundation` error reaching a view model; design
tokens are domain-blind.

## 4. AI engine abstraction

```swift
protocol AIProvider: Sendable {
    var isDemo: Bool { get }
    var displayName: String { get }
    func complete(system: String, messages: [AIMessage]) async throws -> String
}
```

Everything above this line (prompts, conversation state, UI) only ever sees the
protocol. Four concrete adapters today (`Packages/QuireCore/Sources/QuireAI/`):

| Adapter | Engine | Requires | Notes |
|---|---|---|---|
| `ClaudeCodeProvider` | Claude Code (macOS) | `claude` CLI logged in | One `claude -p --output-format stream-json --tools ""` run per request, Quire's system prompt, scratch cwd, no user settings. Reports plan usage (`AIUsageReporting`). |
| `RemoteClaudeProvider` (`QuireRelay`) | Claude Code (iOS) | the Mac online with Quire open | Sends the request AES-GCM-sealed through quire-api to the Mac's `RelayHost`, which runs `ClaudeCodeProvider` there. Injected into the factory (`remoteClaude`). |
| `OpenRouterProvider` | Online | OpenRouter API key | POST `https://openrouter.ai/api/v1/chat/completions`, OpenAI-compatible request/response; takes an injected `URLSession` for testing. |
| `FoundationModelsProvider` | On-device | macOS/iOS 26+, Apple Intelligence enabled | Wraps `FoundationModels.LanguageModelSession`; gated by `SystemLanguageModel.default.availability`. |
| `DemoProvider` | Demo | nothing | Offline, deterministic: mechanical text cleanup for "Improve", plain "I can't do this without a model" otherwise. Never silently fakes a real answer. |

`AIAdapterFactory`, constructed with an `AIConfiguration` (+ an injectable `URLSession`
and on-device-availability closure, for testing), picks one in `make()`:
- `.automatic` → Claude Code if its path is set and executable, else online if a key is
  set, else on-device if available, else demo. On iOS it tries the Mac's Claude Code first
  and falls back to the key or on-device model only when the Mac can't be reached
  (`FallbackProvider`), never to demo.
- `.claudeCode` / `.online` / `.onDevice` / `.demo` → that one specifically, falling back to Demo if
  the forced choice isn't actually usable — never a hard failure, always an honest
  fallback plus a specific explanation of *why* in the UI.

Adding another engine = one new `AIProvider` conformance in `QuireAI` + one branch in
the factory. No app-level changes on either platform.

## 5. Data & storage

Plain files on each device. With sync on (Ajustes → Sincronização), documents and
folders also go to `quire-api` and come down on the other device (`QuireSync`, ADR 0009;
state in `sync.json`, a full backup in `Quire/Backups/` before the first sync):

```
<app's Application Support container>/Quire/Documents/
  index.json              — array of {id, title, created, modified, snippet}
  <uuid>.md                — document body, literal Markdown
  <uuid>.chat.json         — that document's assistant conversation
```

- macOS (no App Sandbox): `~/Library/Application Support/Quire/Documents/`. A library left
  in the old sandbox container is copied there once (`LegacyContainerMigration`).
- iOS container: the app's own sandboxed `Application Support` directory (bundle id `com.quire.QuireiOS`).
- `index.json` is rewritten atomically on every structural change. Dates are ISO 8601.
  Encoding/decoding lives entirely in `DocumentRepository`/`ConversationRepository`
  (`QuirePersistence`) — view models never touch `Data`/`JSONEncoder` directly.
- API key: platform Keychain (`app.quire.openrouter`), never in a plist, never logged.
- A corrupt conversation file is copied to `<name>.corrupt` before being overwritten,
  rather than silently discarded (`StorageError.corruptConversation`).

## 6. Build, signing, distribution, CI

- **Native Xcode project** (`Quire.xcodeproj`, two schemes: `Quire` macOS and `QuireiOS`),
  generated from a checked-in [`project.yml`](project.yml) via
  [XcodeGen](https://github.com/yonaskolb/XcodeGen) — regenerate with `xcodegen generate`
  after editing `project.yml`; CI fails if the committed `.xcodeproj` is stale (ADR 0002).
- Deployment target **26.0** on both platforms, Swift 6.0, strict concurrency on.
- **App Sandbox is off** for macOS (ADR 0008): a sandboxed app's child processes inherit
  the sandbox, and Claude Code then can't read its login or config. Consequence: the Mac
  app ships outside the Mac App Store (Developer ID + notarization).
- Code signing is `Automatic`; **Team and bundle identifiers are still placeholders**
  (`com.quire.Quire`, `com.quire.QuireiOS`) — both must be set to real, App Store
  Connect–registered values before archiving for submission.
- Asset Catalog has `AppIcon`/`AccentColor` slots wired into the build but **no actual
  icon images yet**.
- **CI** (ADR 0002): every check is a Fastlane lane (`fastlane/Fastfile`); CI config
  files only install tools and call `bundle exec fastlane ci`. `ci` runs, in order:
  SwiftLint (errors fail the lane, `.swiftlint.baseline.json` grandfathers old
  warnings), `project.pbxproj`-vs-`project.yml` drift check, `QuireCore` package
  tests, macOS app tests, iOS app tests (on `QUIRE_IOS_SIMULATOR`, default "iPhone 17").
  GitHub Actions is the primary CI; `.gitlab-ci.yml` mirrors the same pipeline.
  `beta` builds the iOS app and ships it to TestFlight (needs `QUIRE_TEAM_ID` +
  an App Store Connect API key, `docs/adr/0002-ci-cd.md`).
- No CocoaPods — Swift Package Manager only, by deliberate decision (ADR 0002).

## 7. Shortcuts (macOS)

| Action | Keys |
|---|---|
| New document | ⌘N |
| Search documents | ⇧⌘F |
| Move to Trash | ⌘⌫ |
| Toggle left sidebar / assistant panel | ⌃⌘S / ⌥⌘0 |
| Improve · Develop · Discuss · Compare | ⌥⌘I · ⌥⌘D · ⌥⌘J · ⌥⌘R |
| Ask assistant / Stop response | ⌥⌘K / ⌘. |
| Send message · Apply change · Discard | ↩ · ⌘↩ · esc |
| Settings | ⌘, |

iOS/iPadOS has no hardware-shortcut table today; selection actions are reachable through
the `FormattingBar` and the assistant's suggestion list (`SuggestionList`/`SuggestionFlow`).

## 8. Known gaps / explicitly out of scope today

- **Not yet submitted anywhere** — signing Team, bundle identifiers, app icon and App
  Store Connect listings are all still placeholder/missing on both platforms (§6).
- **Sync is partial** — documents and folders sync (ADR 0009); assistant conversations
  and deletions don't yet, and there is no real-time push (it polls every minute and on
  returning to the app). The API must be hosted (HTTPS) before a real iPhone can reach it.
- Responses are not streamed — a full reply appears at once behind a thinking
  indicator, not token-by-token.
- No version history beyond the OS undo stack (macOS) / standard edit menu (iOS).
- Restyling re-parses the whole document on every keystroke — fine at essay length,
  would need incremental/paragraph-scoped styling for book-length documents.
- `FoundationModelsProvider` compiles and gates correctly but has never produced a real
  on-device reply in this development environment — Apple Intelligence is not enabled
  on the dev Mac (`SystemLanguageModel.default.availability ==
  .unavailable(.appleIntelligenceNotEnabled)` as of this writing).
- No snapshot tests yet for the iOS views (`DiffRenderer`, `ProposalCardView`,
  `MessageCell`, `FormattingBar`) — tracked work.
- `DocumentListViewModel`'s search is backed by a thread-safe, GCD-protected index
  (`SearchIndexStore`, `docs/adr/0003-concurrency.md`) built in parallel on library
  open and kept current by a background indexing queue — not yet extended to
  conversations (deliberately; see the ADR's "Consequências").
