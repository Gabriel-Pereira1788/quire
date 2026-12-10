// In-memory stand-ins so iOS app tests never touch disk, Keychain or network.

import Foundation
import QuireAI
import QuireDomain

final class DocumentStoreFake: DocumentStoring, @unchecked Sendable {
    var index: [DocumentMeta] = []
    var bodies: [UUID: String] = [:]

    func prepare() throws {}
    func loadIndex() throws -> [DocumentMeta] { index }
    func saveIndex(_ documents: [DocumentMeta]) throws { index = documents }
    func readBody(_ id: UUID) -> String { bodies[id] ?? "" }
    func writeBody(_ id: UUID, _ text: String) throws { bodies[id] = text }
    func removeDocument(_ id: UUID) {}

    var folders: [Folder] = []
    func loadFolders() throws -> [Folder] { folders }
    func saveFolders(_ newFolders: [Folder]) throws { folders = newFolders }
}

final class ConversationStoreFake: ConversationStoring {
    var saved: [UUID: [ChatMessage]] = [:]

    func load(for documentID: UUID) throws -> [ChatMessage] { saved[documentID] ?? [] }
    func save(_ messages: [ChatMessage], for documentID: UUID) throws { saved[documentID] = messages }
}

struct DemoConfiguration: AIConfiguration {
    var engine: AIEngine = .demo
    var model = "test/model"
    var apiKey: String?
}
