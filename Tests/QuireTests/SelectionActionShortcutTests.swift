// The four selection actions are ⌘1 to ⌘4, in the order the selection bar shows them.

import QuireAssistant
import SwiftUI
import XCTest
@testable import Quire

final class SelectionActionShortcutTests: XCTestCase {
    func test_hints_areCommandPlusTheActionPosition() {
        XCTAssertEqual(SelectionAction.allCases.map(\.hint), ["⌘1", "⌘2", "⌘3", "⌘4"])
    }

    func test_keys_areTheDigitsOneToFour() {
        XCTAssertEqual(SelectionAction.allCases.map { $0.key.character }, ["1", "2", "3", "4"])
    }

    func test_order_isImproveDevelopDiscussCompare() {
        XCTAssertEqual(SelectionAction.allCases, [.improve, .develop, .discuss, .compare])
    }

    func test_keys_areUnique() {
        XCTAssertEqual(Set(SelectionAction.allCases.map { $0.key.character }).count, SelectionAction.allCases.count)
    }
}
