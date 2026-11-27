import Foundation
import QuireDomain

/// Offline fallback: no network, no model. Honest about it — performs only a
/// mechanical, local cleanup for "Improve" and otherwise says plainly what it can't do.
public struct DemoProvider: AIProvider {
    private let latency: Duration

    /// `latency` lets the loading state be seen in the app; tests pass `.zero`.
    public init(latency: Duration = .milliseconds(450)) {
        self.latency = latency
    }

    public var isDemo: Bool { true }
    public var displayName: String { "Demo mode" }

    public func complete(system: String, messages: [AIMessage]) async throws -> String {
        try await Task.sleep(for: latency)
        let last = messages.last?.content ?? ""
        if last.contains("<task>improve</task>"), let passage = Prompts.extract("passage", from: last) {
            let cleaned = DemoProvider.mechanicalCleanup(passage)
            return """
            <revision>\(cleaned)</revision>
            <intent>improves</intent>
            <notes>
            - Modo demonstração: só limpeza local (espaços, palavras de apoio, maiúsculas). \
            Nenhum modelo de IA foi usado.
            </notes>
            """
        }
        if last.contains("<task>develop</task>") {
            return """
            **Modo demonstração — nenhum modelo de IA está conectado**, então ainda não posso analisar este trecho.

            Quando houver um provedor configurado, *Desenvolver* procura o passo implícito no seu raciocínio, \
            sugere onde um exemplo ou contraponto fortaleceria o texto e marca o que seria uma ideia nova, e não sua.

            Adicione uma chave de API em **Ajustes** para ativar.
            """
        }
        let words = TextMetrics.wordCount(Prompts.extract("document", from: last) ?? "")
        return """
        **Modo demonstração — nenhum modelo de IA está conectado.** Recebi sua mensagem e \
        o contexto do documento (\(words) palavras), mas não consigo responder bem sem um provedor.

        Adicione uma chave de API do OpenRouter em **Ajustes** para começar uma conversa de verdade.
        """
    }

    public static func mechanicalCleanup(_ text: String) -> String {
        var cleaned = text
        for filler in ["actually ", "basically ", "really ", "just ", "very "] {
            cleaned = cleaned.replacingOccurrences(of: "\\b\(filler)", with: "", options: [.regularExpression, .caseInsensitive])
        }
        cleaned = cleaned.replacingOccurrences(of: #"[ \t]{2,}"#, with: " ", options: .regularExpression)
        cleaned = cleaned.replacingOccurrences(of: #"\s+([,.;:!?])"#, with: "$1", options: .regularExpression)
        // Capitalize sentence starts.
        var out = ""
        var capNext = true
        for ch in cleaned {
            if capNext, ch.isLetter { out.append(contentsOf: ch.uppercased()); capNext = false; continue }
            out.append(ch)
            if ".!?".contains(ch) { capNext = true } else if !ch.isWhitespace { capNext = false }
        }
        return out
    }
}
