// Root coordinator: owns the split view and decides which screen is shown next.
// Library and editor flows live in the extensions beside this file.

import QuireDomain
import UIKit

@MainActor
final class AppCoordinator: NSObject {
    let window: UIWindow
    let environment: AppEnvironment
    let flow: SuggestionFlow
    let split = UISplitViewController(style: .doubleColumn)
    let editorNav = UINavigationController()
    weak var assistantNav: UINavigationController?
    private(set) var openID: UUID?

    private let libraryNav: UINavigationController

    init(window: UIWindow, environment: AppEnvironment) {
        self.window = window
        self.environment = environment
        flow = SuggestionFlow(library: environment.library, assistant: environment.assistant)
        let library = LibraryViewController(library: environment.library)
        libraryNav = UINavigationController(rootViewController: library)
        super.init()
        library.delegate = self
        flow.onReview = { [weak self] in self?.showCompare($0) }
        flow.onAssistantNeeded = { [weak self] in self?.showAssistant() }
        flow.onApplyFailed = { [weak self] in
            self?.showAlert(title: "Couldn’t apply",
                            message: "The original passage has changed since this suggestion was made. "
                                + "Your text is untouched.")
        }
    }

    func start() {
        environment.library.selectedID = nil
        split.setViewController(libraryNav, for: .primary)
        split.setViewController(editorNav, for: .secondary)
        split.preferredDisplayMode = .oneBesideSecondary
        split.preferredSplitBehavior = .tile
        split.delegate = self
        split.view.backgroundColor = Theme.Color.canvas
        showPlaceholder()
        window.rootViewController = split
        window.tintColor = Theme.Color.accent
        window.makeKeyAndVisible()
    }

    func flush() {
        environment.library.flush()
    }

    func open(_ id: UUID) {
        environment.library.flush()
        environment.library.selectedID = id
        environment.assistant.bind(to: id)
        let editor = EditorViewController(library: environment.library, documentID: id)
        editor.delegate = self
        flow.editor = editor
        openID = id
        editorNav.setViewControllers([editor], animated: false)
        split.show(.secondary)
    }

    func closeDocument() {
        environment.library.selectedID = nil
        environment.assistant.bind(to: nil)
        flow.editor = nil
        openID = nil
        showPlaceholder()
    }

    private func showPlaceholder() {
        let placeholder = UIViewController()
        placeholder.view.backgroundColor = Theme.Color.canvas
        let empty = EmptyStateView(title: "A quiet place to think in writing.",
                                   message: "Write freely. When you want a second mind, select a passage and ask — "
                                       + "the assistant suggests, you decide.")
        placeholder.view.addSubviews(empty)
        empty.pinEdges(to: placeholder.view.safeAreaLayoutGuide)
        editorNav.setViewControllers([placeholder], animated: false)
    }
}

extension AppCoordinator: UISplitViewControllerDelegate {
    func splitViewController(_ svc: UISplitViewController,
                             topColumnForCollapsingToProposedTopColumn proposedTopColumn: UISplitViewController.Column)
        -> UISplitViewController.Column {
        openID == nil ? .primary : proposedTopColumn
    }
}
