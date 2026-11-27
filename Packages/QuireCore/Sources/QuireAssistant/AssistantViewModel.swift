import Foundation
import QuireAI
import QuireDomain

/// Conversation state, one thread per document, persisted beside the document.
@MainActor
public final class AssistantViewModel: ObservableObject {
    @Published public private(set) var messages: [ChatMessage] = []
    @Published public var draft = ""
    @Published public var pendingQuote: String?
    @Published public private(set) var isWorking = false
    @Published public var lastError: String?
    @Published public private(set) var provider: AIProvider

    private let conversations: any ConversationStoring
    private let configuration: any AIConfiguration
    private let makeProvider: () -> AIProvider
    private var documentID: UUID?
    private var task: Task<Void, Never>?

    public init(configuration: any AIConfiguration,
                conversations: any ConversationStoring,
                makeProvider: (() -> AIProvider)? = nil) {
        let factory = AIAdapterFactory(configuration: configuration)
        let make = makeProvider ?? { factory.make() }
        self.configuration = configuration
        self.conversations = conversations
        self.makeProvider = make
        self.provider = make()
    }

    public var isDemo: Bool { provider.isDemo }

    /// Why the active provider fell back to Demo — nil when a real provider is in use.
    /// Drives the banner/tooltip in `AssistantPanel`, which must not blame OpenRouter
    /// when the selected engine is On-device or Demo itself.
    public var demoReason: String? {
        guard provider.isDemo else { return nil }
        switch configuration.engine {
        case .demo:
            return "Demo mode is selected in Settings (⌘,)."
        case .online:
            return "No OpenRouter API key is configured. Add one in Settings (⌘,)."
        case .onDevice:
            return "On-device (Apple Intelligence) isn’t available on this Mac. Turn it on in System Settings, or pick a different engine in Settings (⌘,)."
        case .automatic:
            return "No OpenRouter key is set and on-device (Apple Intelligence) isn’t available on this Mac. "
                + "Add a key or turn on Apple Intelligence in Settings (⌘,)."
        }
    }

    public func reloadProvider() { provider = makeProvider() }

    // MARK: Document binding

    public func bind(to id: UUID?) {
        guard id != documentID else { return }
        cancel()
        documentID = id
        draft = ""
        pendingQuote = nil
        lastError = nil
        messages = []
        guard let id else { return }
        do {
            messages = try conversations.load(for: id)
        } catch StorageError.corruptConversation {
            lastError = "This conversation couldn’t be read. A copy of the file was kept next to it."
        } catch {
            lastError = "This conversation couldn’t be loaded."
        }
    }

    public func clear() {
        cancel()
        messages = []
        persist()
    }

    public func cancel() {
        task?.cancel()
        task = nil
        isWorking = false
    }

    // MARK: Chat

    public func send(title: String, body: String) {
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isWorking else { return }
        let quote = pendingQuote
        append(ChatMessage(id: UUID(), role: .user, text: question, quote: quote))
        draft = ""
        pendingQuote = nil
        run {
            let history = self.history(upToLast: 12)
            let prompt = Prompts.chat(question: question, quote: quote, title: title, body: body)
            let reply = try await self.provider.complete(system: Prompts.system, messages: history + [AIMessage(role: .user, content: prompt)])
            self.append(ChatMessage(id: UUID(), role: .assistant, text: reply, isDemo: self.provider.isDemo))
        }
    }

    public func discuss(passage: String) {
        pendingQuote = passage
    }

    public func develop(passage: String, title: String, body: String) {
        append(ChatMessage(id: UUID(), role: .user, text: "Help me develop this idea.", quote: passage))
        run {
            let reply = try await self.provider.complete(system: Prompts.system,
                messages: [AIMessage(role: .user, content: Prompts.develop(passage: passage, title: title, body: body))])
            self.append(ChatMessage(id: UUID(), role: .assistant, text: reply, isDemo: self.provider.isDemo))
        }
    }

    /// Requests an improvement; resolves to a Proposal attached to an assistant message.
    public func improve(passage: String, range: NSRange, title: String, body: String, completion: ((Proposal) -> Void)? = nil) {
        append(ChatMessage(id: UUID(), role: .user, text: "Improve the writing of this passage.", quote: passage))
        run {
            let raw = try await self.provider.complete(system: Prompts.system,
                messages: [AIMessage(role: .user, content: Prompts.improve(passage: passage, title: title, body: body))])
            guard let rev = Prompts.parseRevision(raw) else {
                self.append(ChatMessage(id: UUID(), role: .assistant, text: raw, isDemo: self.provider.isDemo))
                return
            }
            if rev.text == passage {
                self.append(ChatMessage(id: UUID(), role: .assistant,
                                        text: "This passage already reads clearly — I have no changes to suggest.",
                                        isDemo: self.provider.isDemo))
                return
            }
            let proposal = Proposal(id: UUID(), action: "improve", location: range.location, length: range.length,
                             original: passage, revised: rev.text, notes: rev.notes,
                             intentRaw: rev.intent == .reorders ? "reorders" : "improves",
                             status: .pending, isDemo: self.provider.isDemo)
            let summary = rev.notes.isEmpty ? "Here’s a suggested revision." : rev.notes.prefix(3).joined(separator: " ")
            self.append(ChatMessage(id: UUID(), role: .assistant, text: summary, proposal: proposal, isDemo: self.provider.isDemo))
            completion?(proposal)
        }
    }

    public func setStatus(_ status: Proposal.Status, for proposalID: UUID, revised: String? = nil) {
        guard let index = messages.firstIndex(where: { $0.proposal?.id == proposalID }) else { return }
        messages[index].proposal?.status = status
        if let revised { messages[index].proposal?.revised = revised }
        persist()
    }

    // MARK: Private

    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        task?.cancel()
        isWorking = true
        lastError = nil
        task = Task { @MainActor in
            defer { self.isWorking = false }
            do { try await work() } catch is CancellationError { } catch { self.lastError = error.localizedDescription }
        }
    }

    private func append(_ message: ChatMessage) {
        messages.append(message)
        persist()
    }

    private func history(upToLast limit: Int) -> [AIMessage] {
        // Prior turns as plain text (document context is re-sent fresh with each question).
        // The API expects alternating roles starting with a user turn, so merge runs.
        var out: [AIMessage] = []
        for message in messages.dropLast().suffix(limit) {
            let role: AIMessage.Role = message.role == .user ? .user : .assistant
            let content = (message.quote.map { "> \($0)\n\n" } ?? "") + message.text
            if out.isEmpty && role == .assistant { continue }
            if let last = out.last, last.role == role {
                out[out.count - 1].content += "\n\n" + content
            } else {
                out.append(AIMessage(role: role, content: content))
            }
        }
        // The next message we send is a user turn, so history must end on an assistant turn.
        if out.last?.role == .user { out.removeLast() }
        return out
    }

    private func persist() {
        guard let documentID else { return }
        do {
            try conversations.save(messages, for: documentID)
        } catch {
            lastError = "This conversation couldn’t be saved. It is only kept in memory for now."
        }
    }
}
