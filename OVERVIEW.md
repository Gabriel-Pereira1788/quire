# Quire — Product & Technical Overview

Status: working macOS app, native Xcode project, builds and tests green as of this
document. Written as a self-contained brief for anyone (human or agent) picking up
the project without prior context.

## 1. What Quire is

Quire is a native **macOS** writing app: a Markdown editor, a document library, and a
contextual AI assistant that helps the author think without rewriting them. Target
distribution: **Mac App Store**.

Product thesis, in order of priority:
1. **The author's words are never touched without explicit approval.** AI never edits
   the document directly — every suggestion becomes a reviewable `Proposal`.
2. **The AI should help you think, not think for you.** Prompts (`Infra/AI/Prompts.swift`)
   are written to prefer questions and observations over rewrites, and to explicitly
   label when a suggestion introduces a new idea vs. improves an existing one.
3. **Local-first.** Documents are plain `.md` files on disk. No account, no cloud sync.
   AI is optional — the app is fully usable with zero network access (Demo mode).

## 2. Features

### 2.1 Document Library (left sidebar)
- List of documents, newest-modified first, with title + relative date + one-line
  snippet (first non-heading line, Markdown syntax stripped).
- Search (⇧⌘F) filters by title or body content.
- Inline rename (double-click / context menu), delete → moves to macOS Trash
  (recoverable from Finder), not a hard delete.
- New document (⌘N) creates an untitled `.md` + focuses the title field.

### 2.2 Markdown Editor (center)
- Single `NSTextView` (TextKit 1) bridged into SwiftUI. The text storage is **always
  the literal Markdown** — styling only changes *attributes*, never characters, so
  what's on disk is exactly what the user typed.
- Live styling: headings, bold, italic, inline code, links, lists, blockquotes.
  Syntax marks (`#`, `**`, `` ` ``) are dimmed rather than hidden; heading/list markers
  hang into the left margin so the text column stays visually aligned.
- Centered, capped-width column (~68ch) that recenters on window resize.
- Title is a separate field above the body (not inside the scrolling body).
- Word count + autosave status (`Saved` / `Saving…` / `Couldn't save — Retry`) in a
  status line under the editor. Autosave is debounced (600ms after last keystroke);
  flushes immediately on document switch, window close, or quit.
- Selecting text shows a floating action bar (Improve / Develop / Discuss / Compare)
  anchored under the selection; the same four actions are also in the right-click menu.

### 2.3 AI Assistant (right sidebar / inspector)
- Per-document conversation thread, persisted next to the document (`<uuid>.chat.json`),
  reloaded when you switch documents.
- Four selection-driven actions (keyboard: ⌥⌘I / ⌥⌘D / ⌥⌘J / ⌥⌘R):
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
  quote attached when relevant). Return sends, ⇧Return inserts a newline, ⌘. stops
  an in-flight response.
- Suggested conversation starters when a thread is empty ("Find contradictions",
  "What's my main argument?", "Steelman the opposite").
- Every AI-produced message carries an explicit **intent tag**: *Improves wording* /
  *Reorders your idea* / *Introduces a new idea* / *Question for you* — so the author
  always knows whether something is their idea reworded or a new claim.
- Minimize control lives in the assistant panel's own header (leading edge, right next
  to the panel it collapses); a "Show Assistant" button appears in the main toolbar
  only while the panel is hidden, so there's no duplicate control when it's open.

### 2.4 Review / Compare sheet
- Word-level diff (LCS over word+whitespace tokens) between the original passage and
  the proposed revision — side-by-side or inline layout.
- "Edit before applying" switches to a free-text editor over the proposed text before
  committing.
- **Apply** writes through `NSTextView.shouldChangeText`/`didChangeText`, so it is a
  single **⌘Z** — never a second, app-specific undo mechanism. If the original passage
  changed since the suggestion was made (user kept typing), Quire re-locates it by
  exact text match; if that also fails, it refuses and leaves the document untouched
  rather than applying to the wrong place.
- **Discard** marks the proposal discarded in the thread and returns focus to the editor.

### 2.5 Settings (⌘,)
- **AI engine** picker: Automatic / Online (OpenRouter) / On-device (Apple
  Intelligence) / Demo mode — takes effect immediately (no separate save step).
- **OpenRouter** section: API key (stored in Keychain, service `app.quire.openrouter`),
  model id field (any OpenRouter slug, e.g. `anthropic/claude-sonnet-4.5`; default
  `openrouter/auto` lets OpenRouter's router pick). `OPENROUTER_API_KEY` env var
  overrides the stored key (useful for development via Xcode scheme arguments).
- Everything here is one engine swap away from using a different AI vendor entirely —
  see §4.

## 3. Architecture (MVVM, modular by domain)

Full contract lives in [ARCHITECTURE.md](ARCHITECTURE.md); summary:

```
Sources/Quire/
  Modules/{Document,Editor,Assistant,Review,Settings}/
    Models/        domain types, no I/O (DocumentMeta, Proposal, ChatMessage, ...)
    ViewModels/     @MainActor ObservableObject, presentation state only
    Views/          SwiftUI (+ one AppKit bridge: MarkdownTextView)
    Support/        pure algorithms with no state (MarkdownStyler, WordDiff)
  Infra/
    Persistence/    DocumentRepository, ConversationRepository — all disk I/O
    AI/             AIProvider protocol + OpenRouterProvider / FoundationModelsProvider
                    / DemoProvider adapters + AIAdapterFactory + Prompts
    Keychain/       Security.framework wrapper
  App/              AppCoordinator (the only type that knows >1 module) + QuireApp/ContentView
  DesignSystem/      Q.Color/Font/Space/Radius/Size/Motion tokens + generic components
  Support/          TextMetrics and other no-owner utilities
```

Hard rules (enforced by review, not by the compiler — single Xcode target):
- A module never imports another module's Views/ViewModels; cross-module flow goes
  through `AppCoordinator` only.
- ViewModels never touch disk/network/Keychain directly — that's `Infra/`'s job.
- `DesignSystem` is domain-blind (tokens + generic components only); anything styled
  around a specific domain concept (e.g. `IntentTag`) lives in its owning module.

## 4. AI engine abstraction

```swift
protocol AIProvider: Sendable {
    var isDemo: Bool { get }
    var displayName: String { get }
    func complete(system: String, messages: [AIMessage]) async throws -> String
}
```

Everything above this line (prompts, conversation state, UI) only ever sees the
protocol. Three concrete adapters today:

| Adapter | Engine | Requires | Notes |
|---|---|---|---|
| `OpenRouterProvider` | Online | OpenRouter API key | POST `https://openrouter.ai/api/v1/chat/completions`, OpenAI-compatible request/response. Model id fully configurable. |
| `FoundationModelsProvider` | On-device | macOS 26+, Apple Intelligence enabled on-device | Wraps `FoundationModels.LanguageModelSession`; gated by `SystemLanguageModel.default.availability`. |
| `DemoProvider` | Demo | nothing | Offline, deterministic: mechanical text cleanup for "Improve" (filler-word stripping, spacing, capitalization), plain "I can't do this without a model" for everything else. Never silently fakes a real answer. |

`AIAdapterFactory.make()` picks one from `AISettings.engine`:
- `.automatic` → online if a key is set, else on-device if available, else demo.
- `.online` / `.onDevice` / `.demo` → that one specifically, falling back to Demo if
  the forced choice isn't actually usable (e.g. On-device picked but Apple
  Intelligence is off — never a hard failure, always an honest fallback plus a
  specific, correct explanation of *why* in the UI, via `AssistantViewModel.demoReason`).

Adding a fourth engine = one new `AIProvider` conformance in `Infra/AI/` + one branch
in the factory. No other file changes.

## 5. Data & storage

Plain files, no database, no cloud:

```
~/Library/Containers/com.quire.Quire/Data/Library/Application Support/Quire/Documents/
  index.json              — array of {id, title, created, modified, snippet}
  <uuid>.md                — document body, literal Markdown
  <uuid>.chat.json         — that document's assistant conversation
```

(Path is sandbox-redirected — see §6. Pre-sandbox builds used
`~/Library/Application Support/Quire/Documents/` directly.)

- `index.json` is rewritten atomically on every structural change (create/rename/delete,
  and after each debounced body autosave).
- Dates are ISO 8601. Encoding/decoding lives entirely in `DocumentRepository`/
  `ConversationRepository` (`Infra/Persistence/`) — ViewModels never touch `Data`/`JSONEncoder`.
- API key: macOS Keychain (`app.quire.openrouter`), never in a plist, never logged.
- Everything else UI-state (window frame, assistant visibility, selected engine) is
  `UserDefaults`, scoped to the app's sandbox container.

## 6. Build, signing, distribution

- **Native Xcode project** (`Quire.xcodeproj`), generated from a checked-in
  [`project.yml`](project.yml) via [XcodeGen](https://github.com/yonaskolb/XcodeGen)
  — not SwiftPM, not a thin wrapper. The `.xcodeproj` itself is committed so cloning +
  opening works without XcodeGen installed; regenerate with `xcodegen generate` after
  editing `project.yml`.
- Deployment target **macOS 26.0** (`MACOSX_DEPLOYMENT_TARGET`), Xcode 26+, Swift 6.0,
  Swift 6 strict concurrency on (the whole AppKit text-editing stack and the design
  tokens that hold `NSFont`/`NSColor` are explicitly `@MainActor`-isolated).
- **App Sandbox is on** (`Sources/Quire/Quire.entitlements`):
  `com.apple.security.app-sandbox`, `com.apple.security.network.client` (outbound
  OpenRouter calls), `com.apple.security.files.user-selected.read-write`. This is
  mandatory for Mac App Store submission and is already verified working (document
  persistence, Keychain, network all function correctly inside the sandbox container).
- Code signing is `Automatic` with **no Team set yet** and a **placeholder bundle
  identifier** (`com.quire.Quire`) — both must be set to real values (Developer Team,
  App Store Connect–registered bundle id) before archiving for submission.
- Asset Catalog (`Sources/Quire/Assets.xcassets`) has `AppIcon`/`AccentColor` slots
  wired into the build (`ASSETCATALOG_COMPILER_APPICON_NAME`) but **no actual icon
  images yet** — drop them into the appiconset in Xcode.
- Unit tests (`QuireTests`, hosted against the `Quire.app` target) run via `⌘U` or
  `xcodebuild -scheme Quire test`: word-diff reconstruction, prompt-response parsing,
  document persistence round-trip.

## 7. Shortcuts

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

## 8. Known gaps / explicitly out of scope today

- **Not yet submitted anywhere** — signing Team + bundle id + app icon + App Store
  Connect listing are all still placeholder/missing (§6).
- No light appearance — only `.preferredColorScheme(.dark)` is tuned; light-mode
  tokens would mirror the same semantic roles but don't exist yet.
- Responses are not streamed — a full reply appears at once behind a thinking
  indicator with a Stop button, not token-by-token.
- No version history beyond the OS undo stack (the Compare sheet's framing assumes
  this is enough for this product; revisit if that assumption breaks).
- Restyling re-parses the whole document on every keystroke — fine at essay length,
  would need incremental/paragraph-scoped styling for book-length documents.
- `FoundationModelsProvider` compiles and gates correctly but has never produced a
  real on-device reply in this environment — the dev Mac doesn't have Apple
  Intelligence enabled (`SystemLanguageModel.default.availability ==
  .unavailable(.appleIntelligenceNotEnabled)` as of this writing).
- Single platform: AppKit-specific (`NSTextView`, `NSViewRepresentable`) — not
  portable to iOS/iPadOS without a second Editor-module implementation.
