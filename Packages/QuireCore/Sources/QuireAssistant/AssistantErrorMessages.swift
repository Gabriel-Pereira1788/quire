// What the author reads when the AI fails: the cause in plain words, and that their text is untouched.

import QuireDomain

extension AssistantViewModel {
    /// Every AI failure says what happened to the author's text: nothing.
    static func authorMessage(for error: Error) -> String {
        let reason: String
        switch error as? AIError {
        case .notConfigured?: reason = "A IA não está configurada."
        case .http(let code, _)? where code == 401 || code == 403: reason = "O provedor recusou a chave."
        case .http(let code, _)? where code == 429: reason = "O provedor pediu para esperar um pouco."
        case .http(let code, _)? where code == 402: reason = "Faltam créditos na conta do provedor."
        case .http(let code, let detail)?: reason = "O provedor respondeu com erro (\(code))" + suffix(detail)
        case .emptyReply(let why)? where why == "length": reason = "A resposta foi cortada por ser longa demais."
        case .emptyReply?: reason = "O modelo devolveu uma resposta vazia. Tente de novo ou troque o modelo em Ajustes."
        case .badResponse?: reason = "A resposta parou no meio."
        case .transport(let detail)?: reason = "A conexão falhou" + suffix(detail)
        case .unavailable(let detail)?: reason = detail
        case .remote(let detail)?: reason = "O Claude no Mac recusou o pedido" + suffix(detail)
        case nil: reason = "Algo deu errado."
        }
        return reason + " Nada foi alterado no seu texto."
    }

    private static func suffix(_ detail: String) -> String {
        let text = detail.trimmingCharacters(in: .whitespacesAndNewlines).prefix(140)
        return text.isEmpty ? "." : ": \(text)" + (text.hasSuffix(".") ? "" : ".")
    }
}
