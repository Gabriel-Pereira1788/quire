import XCTest
@testable import QuirePersistence

/// Uses a unique service name per test and always cleans up, so the user's real items are never touched.
final class KeychainTests: XCTestCase {
    private func makeService() -> String { "app.quire.tests.\(UUID().uuidString)" }

    func test_read_whenNothingStored_returnsNil() {
        XCTAssertNil(Keychain.read(service: makeService()))
    }

    func test_write_thenRead_roundTripsValue() {
        let service = makeService()
        defer { Keychain.delete(service: service) }

        Keychain.write("secret", service: service)

        XCTAssertEqual(Keychain.read(service: service), "secret")
    }

    func test_write_whenAlreadyStored_replacesValue() {
        let service = makeService()
        defer { Keychain.delete(service: service) }
        Keychain.write("old", service: service)

        Keychain.write("new", service: service)

        XCTAssertEqual(Keychain.read(service: service), "new")
    }

    func test_delete_removesValue() {
        let service = makeService()
        Keychain.write("secret", service: service)

        Keychain.delete(service: service)

        XCTAssertNil(Keychain.read(service: service))
    }
}
