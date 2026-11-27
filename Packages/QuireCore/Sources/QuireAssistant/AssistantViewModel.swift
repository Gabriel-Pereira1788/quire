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
            return "O modo demonstração está ativado em Ajustes (⌘,)."
        case .online:
            return "Nenhuma chave de API do OpenRouter está configurada. Adicione uma em Ajustes (⌘,)."
        case .onDevice:
            return "A IA no aparelho (Apple Intelligence) não está disponível neste Mac. "
                + "Ative-a em Ajustes do Sistema ou escolha outro motor em Ajustes (⌘,)."
        case .automatic:
            return "Não há chave do OpenRouter e a IA no aparelho (Apple Intelligence) não está disponível neste Mac. "
                + "Adicione uma chave ou ative a Apple Intelligence em Ajustes (⌘,)."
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
            lastError = "Não foi possível ler esta conversa. Uma cópia do arquivo foi guardada ao lado dele."
        } catch {
            lastError = "Não foi possível carregar esta conversa."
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
        append(ChatMessage(id: UUID(), role: .user, text: "Ajude-me a desenvolver esta ideia.", quote: passage))
        run {
            let reply = try await self.provider.complete(system: Prompts.system,
                messages: [AIMessage(role: .user, content: Prompts.develop(passage: passage, title: title, body: body))])
            self.append(ChatMessage(id: UUID(), role: .assistant, text: reply, isDemo: self.provider.isDemo))
        }
    }

    /// Requests an improvement; resolves to a Proposal attached to an assistant message.
    public func improve(passage: String, range: NSRange, title: String, body: String, completion: ((Proposal) -> Void)? = nil) {
        append(ChatMessage(id: UUID(), role: .user, text: "Melhore a redação deste trecho.", quote: passage))
        run {
            let raw = try await self.provider.complete(system: Prompts.system,
                messages: [AIMessage(role: .user, content: Prompts.improve(passage: passage, title: title, body: body))])
            guard let rev = Prompts.parseRevision(raw) else {
                self.append(ChatMessage(id: UUID(), role: .assistant, text: raw, isDemo: self.provider.isDemo))
                return
            }
            if rev.text == passage {
                self.append(ChatMessage(id: UUID(), role: .assistant,
                                        text: "Este trecho já está claro — não tenho mudanças a sugerir.",
                                        isDemo: self.provider.isDemo))
                return
            }
            let proposal = Proposal(id: UUID(), action: "improve", location: range.location, length: range.length,
                             original: passage, revised: rev.text, notes: rev.notes,
                             intentRaw: rev.intent == .reorders ? "reorders" : "improves",
                             status: .pending, isDemo: self.provider.isDemo)
            let notes = rev.notes.prefix(3).joined(separator: " ")
            let summary = rev.notes.isEmpty ? "Esta é uma sugestão de revisão." : notes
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

    /// Every AI failure says what happened to the author's text: nothing.
    static func authorMessage(for error: Error) -> String {
        let reason: String
        switch error as? AIError {
        case .notConfigured?: reason = "A IA não está configurada."
        case .http(let code, _)? where code == 401 || code == 403: reason = "O provedor recusou a chave."
        case .http(let code, _)? where code == 429: reason = "O provedor pediu para esperar um pouco."
        case .http(let code, _)?: reason = "O provedor respondeu com erro (\(code))."
        case .badResponse?: reason = "A resposta parou no meio."
        case .transport?: reason = "A conexão falhou."
        case nil: reason = "Algo deu errado."
        }
        return reason + " Nada foi alterado no seu texto."
    }

    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        task?.cancel()
        isWorking = true
        lastError = nil
        task = Task { @MainActor in
            defer { self.isWorking = false }
            do {
                try await work()
            } catch is CancellationError {
                return
            } catch {
                self.lastError = Self.authorMessage(for: error)
            }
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
            lastError = "Não foi possível salvar esta conversa. Por enquanto ela só existe na memória."
        }
    }
}
