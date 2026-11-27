// MVC: the controller owns the text view, keeps it styled and mirrors edits into the library.
// Selection actions are forwarded to the delegate, which decides what the assistant does.

import Combine
import QuireAssistant
import QuireDocuments
import QuireDomain
import UIKit

@MainActor
protocol EditorViewControllerDelegate: AnyObject {
    func editor(_ editor: EditorViewController, didChoose action: SelectionAction, passage: String, range: NSRange)
    func editorDidRequestAssistant(_ editor: EditorViewController)
}

final class EditorViewController: UIViewController {
    weak var delegate: EditorViewControllerDelegate?

    private let library: DocumentListViewModel
    private let documentID: UUID
    private let textView = EditorTextView()
    private let statusBar = EditorStatusBar()
    private var cancellables = Set<AnyCancellable>()

    init(library: DocumentListViewModel, documentID: UUID) {
        self.library = library
        self.documentID = documentID
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.Color.canvas
        layout()
        configureNavigation()
        textView.delegate = self
        textView.text = library.body(for: documentID)
        textView.style()
        refreshStatus()
        library.$documents.combineLatest(library.$saveState)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refreshChrome() }
            .store(in: &cancellables)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if textView.text.isEmpty { textView.becomeFirstResponder() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        library.flush(documentID)
    }

    private func layout() {
        view.addSubviews(textView, statusBar)
        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            textView.leadingAnchor.constraint(equalTo: view.readableContentGuide.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: view.readableContentGuide.trailingAnchor),
            textView.bottomAnchor.constraint(equalTo: statusBar.topAnchor),
            statusBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            statusBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            statusBar.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)
        ])
    }

    private func configureNavigation() {
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.style = .editor
        navigationItem.renameDelegate = self
        let open = UIAction(image: UIImage(systemName: "sparkles")) { [weak self] _ in
            guard let self else { return }
            delegate?.editorDidRequestAssistant(self)
        }
        let assistant = UIBarButtonItem(primaryAction: open)
        assistant.accessibilityLabel = "Assistant"
        assistant.accessibilityIdentifier = "editor.assistant"
        navigationItem.rightBarButtonItem = assistant
        refreshChrome()
    }

    private func refreshChrome() {
        navigationItem.title = library.documents.first { $0.id == documentID }?.title ?? "Untitled"
        refreshStatus()
    }

    private func refreshStatus() {
        statusBar.update(saveState: library.saveState, words: TextMetrics.wordCount(textView.text))
    }
}

extension EditorViewController: UITextViewDelegate {
    func textViewDidChange(_ textView: UITextView) {
        library.updateBody(documentID, textView.text)
        self.textView.style()
        refreshStatus()
    }

    func textView(_ textView: UITextView, editMenuForTextIn range: NSRange,
                  suggestedActions: [UIMenuElement]) -> UIMenu? {
        guard range.length > 0 else { return nil }
        let passage = (textView.text as NSString).substring(with: range)
        let actions = SelectionAction.allCases.map { action in
            UIAction(title: action.title, image: UIImage(systemName: action.symbol)) { [weak self] _ in
                guard let self else { return }
                delegate?.editor(self, didChoose: action, passage: passage, range: range)
            }
        }
        return UIMenu(children: [UIMenu(options: .displayInline, children: actions)] + suggestedActions)
    }
}

extension EditorViewController: UINavigationItemRenameDelegate {
    func navigationItem(_ navigationItem: UINavigationItem, didEndRenamingWith title: String) {
        library.rename(documentID, to: title)
    }
}

extension EditorViewController: TextEditing {
    func replace(original: String, at range: NSRange, with replacement: String) -> Bool {
        let text = textView.text as NSString
        var target = range
        let fits = NSMaxRange(range) <= text.length && text.substring(with: range) == original
        if !fits {
            target = text.range(of: original)
            guard target.location != NSNotFound else { return false }
        }
        guard textView.replace(range: target, with: replacement) else { return false }
        textViewDidChange(textView)
        textView.scrollRangeToVisible(textView.selectedRange)
        return true
    }
}
