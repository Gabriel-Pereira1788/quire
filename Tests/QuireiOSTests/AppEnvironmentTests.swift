// The composition root picks isolated, offline wiring when launched for UI tests.

import QuireAI
import XCTest
@testable import Quire

@MainActor
final class AppEnvironmentTests: XCTestCase {
    func test_make_withUITestingArgument_usesDemoEngineAndEmptyLibrary() {
        let environment = AppEnvironment.make(arguments: ["-uitesting"])

        XCTAssertEqual(environment.settings.engine, .demo)
        XCTAssertEqual(environment.library.documents, [])
    }

    func test_makeUITesting_isolatesStoragePerLaunch() {
        let first = AppEnvironment.makeUITesting()
        first.library.create(title: "Only here")

        let second = AppEnvironment.makeUITesting()

        XCTAssertEqual(second.library.documents, [])
    }
}
