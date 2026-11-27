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
        case .http(let code, _)?: reason = "O provedor respondeu com erro (\(code))."
        case .badResponse?: reason = "A resposta parou no meio."
        case .transport?: reason = "A conexão falhou."
        case nil: reason = "Algo deu errado."
        }
        return reason + " Nada foi alterado no seu texto."
    }
}
