// Shared fakes and helpers: the view model gets injected configuration, provider and storage,
// so these tests never touch UserDefaults, the Keychain, the disk or the network.

import Combine
import QuireAI
import QuireDomain
import XCTest
@testable import QuireAssistant

struct TestConfiguration: AIConfiguration {
    var engine: AIEngine = .demo
    var model = "test/model"
    var apiKey: String?
}

final class ProviderSpy: AIProvider, @unchecked Sendable {
    // Safe: every access to `recorded` goes through `lock`.
    private let lock = NSLock()
    private var recorded: [[AIMessage]] = []
    let isDemo = false
    let displayName = "spy"

    var requests: [[AIMessage]] { lock.withLock { recorded } }

    func complete(system: String, messages: [AIMessage]) async throws -> String {
        lock.withLock { recorded.append(messages) }
        return "reply"
    }
}

final class ConversationStoreFake: ConversationStoring {
    var saved: [UUID: [ChatMessage]] = [:]
    var loadError: StorageError?
    var saveError: StorageError?

    func load(for documentID: UUID) throws -> [ChatMessage] {
        if let loadError { throw loadError }
        return saved[documentID] ?? []
    }

    func save(_ messages: [ChatMessage], for documentID: UUID) throws {
        if let saveError { throw saveError }
        saved[documentID] = messages
    }
}

@MainActor
class AssistantTestCase: XCTestCase {
    let documentID = UUID()

    func makeProviderSUT(configuration: TestConfiguration = TestConfiguration()) -> AssistantViewModel {
        AssistantViewModel(configuration: configuration,
                           conversations: ConversationStoreFake(),
                           makeProvider: { AIAdapterFactory(configuration: configuration).make() })
    }

    func makeSUT(provider: AIProvider? = nil,
                 store: ConversationStoreFake = ConversationStoreFake())
        -> (sut: AssistantViewModel, store: ConversationStoreFake) {
        let sut = makeViewModel(provider: provider, store: store)
        sut.bind(to: documentID)
        return (sut, store)
    }

    func makeViewModel(provider: AIProvider? = nil, store: ConversationStoreFake) -> AssistantViewModel {
        let make: () -> AIProvider = { provider ?? DemoProvider(latency: .zero) }
        return AssistantViewModel(configuration: TestConfiguration(), conversations: store, makeProvider: make)
    }

    func makeDemoViewModel() -> AssistantViewModel {
        makeViewModel(store: ConversationStoreFake())
    }

    func waitUntilIdle(_ sut: AssistantViewModel) async {
        guard sut.isWorking else { return }
        var cancellable: AnyCancellable?
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            cancellable = sut.$isWorking.filter { !$0 }.first().sink { _ in continuation.resume() }
        }
        cancellable?.cancel()
    }
}
