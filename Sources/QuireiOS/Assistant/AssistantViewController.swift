// MVVM: shows the conversation held by the shared view model and forwards intent to the delegate.

import Combine
import QuireAssistant
import QuireDomain
import UIKit

@MainActor
protocol AssistantViewControllerDelegate: AnyObject {
    func assistantDidRequestSend(_ controller: AssistantViewController)
    func assistant(_ controller: AssistantViewController, didRequestReview proposal: Proposal)
    func assistantDidRequestClose(_ controller: AssistantViewController)
}

final class AssistantViewController: UIViewController {
    weak var delegate: AssistantViewControllerDelegate?

    private let assistant: AssistantViewModel
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let banner = DemoBannerView()
    private let status = AssistantStatusView()
    private let composer = ComposerView()
    private var rendered: [ChatMessage] = []
    private var cancellables = Set<AnyCancellable>()

    init(assistant: AssistantViewModel) {
        self.assistant = assistant
        super.init(nibName: nil, bundle: nil)
        title = "Assistant"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.Color.canvas
        configureTable()
        configureNavigation()
        wireCallbacks()
        layout()
        assistant.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.refresh() }
            .store(in: &cancellables)
        refresh()
    }

    private func configureTable() {
        tableView.dataSource = self
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.keyboardDismissMode = .interactive
        tableView.allowsSelection = false
        tableView.register(MessageCell.self, forCellReuseIdentifier: MessageCell.identifier)
        tableView.accessibilityIdentifier = "assistant.messages"
    }

    private func configureNavigation() {
        let close = UIAction { [weak self] _ in
            guard let self else { return }
            delegate?.assistantDidRequestClose(self)
        }
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: close)
        navigationItem.rightBarButtonItem?.accessibilityIdentifier = "assistant.close"
        let clear = UIAction(image: UIImage(systemName: "trash")) { [weak self] _ in self?.assistant.clear() }
        navigationItem.leftBarButtonItem = UIBarButtonItem(primaryAction: clear)
        navigationItem.leftBarButtonItem?.accessibilityLabel = "Clear conversation"
    }

    private func wireCallbacks() {
        composer.onTextChange = { [weak self] in self?.assistant.draft = $0 }
        composer.onRemoveQuote = { [weak self] in self?.assistant.pendingQuote = nil }
        composer.onBeginEditing = { [weak self] in self?.expandSheet() }
        composer.onSend = { [weak self] in
            guard let self else { return }
            delegate?.assistantDidRequestSend(self)
        }
        status.onStop = { [weak self] in self?.assistant.cancel() }
        status.onDismiss = { [weak self] in self?.assistant.lastError = nil }
    }

    private func layout() {
        view.addSubviews(banner, tableView, status, composer)
        NSLayoutConstraint.activate([
            banner.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            banner.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            banner.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.topAnchor.constraint(equalTo: banner.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: status.topAnchor),
            status.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            status.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            status.bottomAnchor.constraint(equalTo: composer.topAnchor),
            composer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            composer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            composer.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)
        ])
    }

    private func expandSheet() {
        guard let sheet = sheetPresentationController else { return }
        sheet.animateChanges { sheet.selectedDetentIdentifier = .large }
    }

    private func refresh() {
        banner.update(reason: assistant.demoReason)
        status.update(isWorking: assistant.isWorking, error: assistant.lastError)
        if composer.text != assistant.draft { composer.text = assistant.draft }
        composer.update(quote: assistant.pendingQuote, canSend: !assistant.isWorking)
        if tableView.backgroundView == nil && assistant.messages.isEmpty { tableView.backgroundView = makeEmptyState() }
        guard rendered != assistant.messages else { return }
        rendered = assistant.messages
        tableView.reloadData()
        tableView.layoutIfNeeded()
        tableView.backgroundView = rendered.isEmpty ? makeEmptyState() : nil
        guard !rendered.isEmpty else { return }
        tableView.scrollToRow(at: IndexPath(row: rendered.count - 1, section: 0), at: .bottom, animated: true)
    }

    private func makeEmptyState() -> UIView {
        EmptyStateView(title: "Think out loud about this document.",
                       message: "Ask a question, or select a passage and choose Improve, Develop or Discuss. "
                           + "Nothing in your document changes unless you apply it.")
    }
}

extension AssistantViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { rendered.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: MessageCell.identifier, for: indexPath)
        (cell as? MessageCell)?.configure(rendered[indexPath.row],
                                          onReview: { [weak self] proposal in
            guard let self else { return }
            delegate?.assistant(self, didRequestReview: proposal)
        }, onCopy: { UIPasteboard.general.string = $0.revised })
        return cell
    }
}
