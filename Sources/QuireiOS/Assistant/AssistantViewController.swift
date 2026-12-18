// MVVM: shows the conversation held by the shared view model and forwards intent to the delegate.

import Combine
import QuireAI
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
    private let connectivity: ConnectivityMonitor
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let banner = NoticeBannerView()
    private let status = AssistantStatusView()
    private let composer = ComposerView()
    private let usageRing = UsageRingView()
    private var rendered: [ChatMessage] = []
    private var cancellables = Set<AnyCancellable>()

    init(assistant: AssistantViewModel, connectivity: ConnectivityMonitor) {
        self.assistant = assistant
        self.connectivity = connectivity
        super.init(nibName: nil, bundle: nil)
        title = "Assistente"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.Color.surface
        configureTable()
        configureNavigation()
        wireCallbacks()
        connectivity.onChange = { [weak self] in self?.refresh() }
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
        usageRing.addAction(UIAction { [weak self] _ in self?.showUsage() }, for: .primaryActionTriggered)
        navigationItem.rightBarButtonItems?.append(UIBarButtonItem(customView: usageRing))
        let clear = UIAction(image: UIImage(systemName: "trash")) { [weak self] _ in self?.assistant.clear() }
        navigationItem.leftBarButtonItem = UIBarButtonItem(primaryAction: clear)
        navigationItem.leftBarButtonItem?.accessibilityLabel = "Limpar conversa"
    }

    private func wireCallbacks() {
        composer.onTextChange = { [weak self] in self?.assistant.draft = $0 }
        composer.onRemoveQuote = { [weak self] in self?.assistant.pendingQuote = nil }
        composer.onBeginEditing = { [weak self] in self?.expandSheet() }
        composer.onSend = { [weak self] in
            guard let self else { return }
            delegate?.assistantDidRequestSend(self)
        }
        composer.onStop = { [weak self] in self?.assistant.cancel() }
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

    private var subtitleText: String {
        let engine = assistant.isDemo ? "Demonstração" : assistant.provider.displayName
        return "Documento inteiro · \(engine)"
    }

    private func refresh() {
        banner.update(AssistantNotice.current(isDemo: assistant.isDemo,
                                              usesNetwork: assistant.provider is OpenRouterProvider,
                                              isOnline: connectivity.isOnline))
        navigationItem.subtitle = subtitleText
        status.update(isWorking: assistant.isWorking, error: assistant.lastError)
        usageRing.update(assistant.usage)
        if composer.text != assistant.draft { composer.text = assistant.draft }
        composer.update(quote: assistant.pendingQuote, working: assistant.isWorking)
        if tableView.backgroundView == nil && assistant.messages.isEmpty { tableView.backgroundView = makeEmptyState() }
        guard rendered != assistant.messages else { return }
        rendered = assistant.messages
        tableView.reloadData()
        tableView.layoutIfNeeded()
        tableView.backgroundView = rendered.isEmpty ? makeEmptyState() : nil
        guard !rendered.isEmpty else { return }
        tableView.scrollToRow(at: IndexPath(row: rendered.count - 1, section: 0), at: .bottom, animated: true)
    }

    private func showUsage() {
        guard let usage = usageRing.usage else { return }
        let alert = UIAlertController(title: "Plano do Claude", message: UsageRingView.details(for: usage),
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    private func makeEmptyState() -> UIView {
        EmptyStateView(title: "Pense em voz alta sobre este documento.",
                       message: "Faça uma pergunta ou selecione um trecho e escolha Melhorar, Desenvolver ou Discutir. "
                           + "Nada muda no seu texto a menos que você aplique.")
    }
}

extension AssistantViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { rendered.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: MessageCell.identifier, for: indexPath)
        (cell as? MessageCell)?.configure(rendered[indexPath.row]) { [weak self] proposal in
            guard let self else { return }
            delegate?.assistant(self, didRequestReview: proposal)
        }
        return cell
    }
}
