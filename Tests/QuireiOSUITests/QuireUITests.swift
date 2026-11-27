// End-to-end flows on the iOS app, in demo mode with isolated storage (no network, no real data).

import XCTest

@MainActor
final class QuireUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        app.launchArguments = ["-uitesting"]
        app.launch()
    }

    private func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func createDocument() {
        app.buttons["library.new"].tap()
        XCTAssertTrue(app.textViews["editor.text"].waitForExistence(timeout: 5))
    }

    func test_launch_whenLibraryIsEmpty_showsEmptyState() {
        XCTAssertTrue(app.staticTexts["No documents yet"].waitForExistence(timeout: 5))
    }

    func test_newDocument_opensEditorAndCountsTypedWords() {
        createDocument()

        app.textViews["editor.text"].typeText("Hello brave new world")

        XCTAssertTrue(app.staticTexts["4 words"].waitForExistence(timeout: 5))
    }

    func test_assistant_whenAskingAQuestion_repliesInDemoMode() {
        createDocument()
        app.buttons["editor.assistant"].tap()
        let composer = app.textViews["assistant.composer"]
        XCTAssertTrue(composer.waitForExistence(timeout: 5))

        composer.tap()
        composer.typeText("What is this about?")
        app.buttons["assistant.send"].tap()

        let reply = app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'no AI model is connected'"))
        XCTAssertTrue(reply.firstMatch.waitForExistence(timeout: 10))
    }

    func test_library_afterCreatingDocument_listsIt() {
        createDocument()
        app.textViews["editor.text"].typeText("Notes on writing")
        app.navigationBars.buttons.firstMatch.tap()

        XCTAssertTrue(app.tables["library.list"].staticTexts["Notes on writing"].waitForExistence(timeout: 5))
    }

    func test_improve_whenSelectingText_proposesAChangeThatCanBeApplied() {
        createDocument()
        let text = app.textViews["editor.text"]
        text.typeText("it  actually works .")

        text.press(forDuration: 1.2)
        app.menuItems["Select All"].tap()
        snapshot("menu")
        app.descendants(matching: .any)["Improve writing"].firstMatch.tap()
        snapshot("after-improve")
        let review = app.buttons["assistant.review"].firstMatch
        XCTAssertTrue(review.waitForExistence(timeout: 10))
        review.tap()
        let apply = app.buttons["compare.apply"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        apply.tap()

        let applied = NSPredicate(format: "value == 'It works.'")
        expectation(for: applied, evaluatedWith: text)
        waitForExpectations(timeout: 10)
    }
}
