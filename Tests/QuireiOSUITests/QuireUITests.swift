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
        XCTAssertTrue(app.staticTexts["Nenhum documento ainda"].waitForExistence(timeout: 5))
    }

    func test_newDocument_opensEditorAndCountsTypedWords() {
        createDocument()

        app.textViews["editor.text"].typeText("Hello brave new world")

        let subtitle = app.navigationBars.staticTexts.containing(
            NSPredicate(format: "label CONTAINS '4 palavras' AND label CONTAINS '21 caracteres'"))
        XCTAssertTrue(subtitle.firstMatch.waitForExistence(timeout: 5))
    }

    func test_assistant_whenAskingAQuestion_repliesInDemoMode() {
        createDocument()
        app.buttons["editor.assistant"].tap()
        let composer = app.textViews["assistant.composer"]
        XCTAssertTrue(composer.waitForExistence(timeout: 5))

        composer.tap()
        composer.typeText("What is this about?")
        app.buttons["assistant.send"].tap()

        let phrase = NSPredicate(format: "label CONTAINS 'nenhum modelo de IA está conectado'")
        let reply = app.staticTexts.containing(phrase)
        XCTAssertTrue(reply.firstMatch.waitForExistence(timeout: 10))
    }

    func test_library_afterCreatingDocument_listsIt() {
        createDocument()
        app.textViews["editor.text"].typeText("Notes on writing")
        app.navigationBars.buttons.firstMatch.tap()

        let phrase = NSPredicate(format: "label CONTAINS 'Notes on writing'")
        let preview = app.tables["library.list"].staticTexts.containing(phrase)
        XCTAssertTrue(preview.firstMatch.waitForExistence(timeout: 5))
    }

    func test_settings_opensSwiftUISheetAndSavesModelName() {
        app.buttons["library.settings"].tap()
        let modelField = app.textFields["settings.model"]
        XCTAssertTrue(modelField.waitForExistence(timeout: 5))
        snapshot("settings")

        modelField.tap()
        modelField.typeText("anthropic/claude-sonnet-4.5")
        app.navigationBars.buttons["Concluir"].tap()

        XCTAssertTrue(app.staticTexts["Nenhum documento ainda"].waitForExistence(timeout: 5))
    }

    func test_formattingBar_whenTappingBold_insertsMarkersAroundWhatYouType() {
        createDocument()
        let text = app.textViews["editor.text"]
        text.typeText("hello ")

        app.buttons["format.bold"].tap()
        text.typeText("world")

        XCTAssertEqual(text.value as? String, "hello **world**")
    }

    private func openReview() {
        createDocument()
        let text = app.textViews["editor.text"]
        text.typeText("it  actually works .")
        text.press(forDuration: 1.2)
        app.menuItems["Select All"].tap()
        app.descendants(matching: .any)["Melhorar"].firstMatch.tap()
        let review = app.buttons["assistant.review"].firstMatch
        XCTAssertTrue(review.waitForExistence(timeout: 10))
        review.tap()
        XCTAssertTrue(app.buttons["compare.apply"].waitForExistence(timeout: 5))
    }

    func test_review_showsTwoColumnsOnlyInRegularWidth() {
        openReview()

        let isRegular = app.windows.firstMatch.horizontalSizeClass == .regular
        _ = app.textViews["compare.text"].waitForExistence(timeout: 5)

        XCTAssertEqual(app.textViews["compare.proposal"].isHittable, isRegular)
        XCTAssertEqual(app.segmentedControls.firstMatch.exists, !isRegular)
    }

    func test_improve_whenSelectingText_proposesAChangeThatCanBeApplied() {
        createDocument()
        let text = app.textViews["editor.text"]
        text.typeText("it  actually works .")

        text.press(forDuration: 1.2)
        app.menuItems["Select All"].tap()
        snapshot("menu")
        app.descendants(matching: .any)["Melhorar"].firstMatch.tap()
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

    func test_library_searchFiltersToMatchingBodyTextOnly() {
        createDocument()
        app.textViews["editor.text"].typeText("Apple orchard notes")
        app.navigationBars.buttons.firstMatch.tap()

        createDocument()
        app.textViews["editor.text"].typeText("Banana bread recipe")
        app.navigationBars.buttons.firstMatch.tap()

        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("Apple")

        let list = app.tables["library.list"]
        let apple = list.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Apple orchard'"))
        XCTAssertTrue(apple.firstMatch.waitForExistence(timeout: 5))
        let banana = list.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Banana bread'"))
        XCTAssertFalse(banana.firstMatch.exists)
    }

    func test_library_deletingDocument_viaSwipeRemovesItFromList() {
        createDocument()
        app.textViews["editor.text"].typeText("Temporary note")
        app.navigationBars.buttons.firstMatch.tap()

        let cell = app.tables["library.list"].cells.firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.swipeLeft()
        app.buttons["Apagar"].tap()
        app.alerts.buttons["Apagar"].tap()

        XCTAssertTrue(app.staticTexts["Nenhum documento ainda"].waitForExistence(timeout: 5))
    }

    func test_library_renamingDocument_viaContextMenuUpdatesTitle() {
        createDocument()
        app.textViews["editor.text"].typeText("Original content")
        app.navigationBars.buttons.firstMatch.tap()

        let cell = app.tables["library.list"].cells.firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 5))
        cell.press(forDuration: 1.0)
        let rename = app.buttons["Renomear"]
        XCTAssertTrue(rename.waitForExistence(timeout: 5))
        rename.tap()

        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        let field = alert.textFields.firstMatch
        field.tap()
        app.typeKey("a", modifierFlags: .command)
        field.typeText("Notas renomeadas")
        alert.buttons["Renomear"].tap()

        XCTAssertTrue(app.tables["library.list"].staticTexts["Notas renomeadas"].waitForExistence(timeout: 5))
    }

    func test_improve_whenDiscardingProposal_leavesOriginalTextUnchanged() {
        createDocument()
        let text = app.textViews["editor.text"]
        text.typeText("it  actually works .")

        text.press(forDuration: 1.2)
        app.menuItems["Select All"].tap()
        app.descendants(matching: .any)["Melhorar"].firstMatch.tap()
        let review = app.buttons["assistant.review"].firstMatch
        XCTAssertTrue(review.waitForExistence(timeout: 10))
        review.tap()
        let discard = app.buttons["Descartar"]
        XCTAssertTrue(discard.waitForExistence(timeout: 5))
        discard.tap()

        let unchanged = NSPredicate(format: "value == 'it  actually works .'")
        expectation(for: unchanged, evaluatedWith: text)
        waitForExpectations(timeout: 10)
    }

    func test_folders_dragDocumentIntoFolder_thenDeletingFolderKeepsTheDocument() {
        createDocument()
        app.textViews["editor.text"].typeText("Poema de teste")
        app.navigationBars.buttons.firstMatch.tap()

        app.buttons["library.newFolder"].tap()
        let renameAlert = app.alerts.firstMatch
        XCTAssertTrue(renameAlert.waitForExistence(timeout: 5))
        renameAlert.buttons["Cancelar"].tap() // keeps the default name "Nova pasta"

        let folderRow = app.tables["library.list"].staticTexts["Nova pasta"]
        let documentRow = app.tables["library.list"].staticTexts["Sem título"]
        XCTAssertTrue(folderRow.waitForExistence(timeout: 5))
        XCTAssertTrue(documentRow.waitForExistence(timeout: 5))

        documentRow.press(forDuration: 1.0, thenDragTo: folderRow)

        // Collapsing the folder hides its documents — the document disappearing (and
        // reappearing on expand) is the observable proof the drag actually moved it in.
        folderRow.tap()
        XCTAssertFalse(documentRow.waitForExistence(timeout: 3))
        folderRow.tap()
        XCTAssertTrue(documentRow.waitForExistence(timeout: 3))

        let cell = app.tables["library.list"].cells.containing(.staticText, identifier: "Nova pasta").firstMatch
        cell.swipeLeft()
        app.buttons["Apagar pasta"].tap()
        app.alerts.buttons["Apagar pasta"].tap()

        XCTAssertFalse(folderRow.waitForExistence(timeout: 3))
        XCTAssertTrue(documentRow.waitForExistence(timeout: 3))
    }

    func test_folders_movingDocumentViaContextMenu_putsItInTheChosenFolder() {
        createDocument()
        app.textViews["editor.text"].typeText("Ensaio de teste")
        app.navigationBars.buttons.firstMatch.tap()

        app.buttons["library.newFolder"].tap()
        let renameAlert = app.alerts.firstMatch
        XCTAssertTrue(renameAlert.waitForExistence(timeout: 5))
        renameAlert.buttons["Cancelar"].tap() // keeps the default name "Nova pasta"

        let documentRow = app.tables["library.list"].staticTexts["Sem título"]
        XCTAssertTrue(documentRow.waitForExistence(timeout: 5))
        documentRow.press(forDuration: 1.2)
        app.buttons["Mover para"].tap()
        let moveSheet = app.sheets.firstMatch
        XCTAssertTrue(moveSheet.waitForExistence(timeout: 5))
        moveSheet.buttons["Nova pasta"].tap()

        let folderRow = app.tables["library.list"].staticTexts["Nova pasta"]
        folderRow.tap() // collapse
        XCTAssertFalse(documentRow.waitForExistence(timeout: 3))
    }
}
