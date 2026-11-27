// The document list: search, create, rename and delete. Presentation only; state lives in the view model.

import Combine
import QuireDocuments
import QuireDomain
import UIKit

@MainActor
protocol LibraryViewControllerDelegate: AnyObject {
    func library(_ controller: LibraryViewController, didSelect id: UUID)
    func libraryDidRequestNewDocument(_ controller: LibraryViewController)
    func library(_ controller: LibraryViewController, didRequestRename id: UUID)
    func library(_ controller: LibraryViewController, didRequestDelete id: UUID)
    func libraryDidRequestSettings(_ controller: LibraryViewController)
}

final class LibraryViewController: UIViewController {
    weak var delegate: LibraryViewControllerDelegate?

    private let library: DocumentListViewModel
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let searchController = UISearchController(searchResultsController: nil)
    private let countLabel = UILabel()
    private var cancellables = Set<AnyCancellable>()
    private lazy var dataSource = makeDataSource()

    init(library: DocumentListViewModel) {
        self.library = library
        super.init(nibName: nil, bundle: nil)
        title = "Documentos"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.Color.paper
        configureTable()
        configureNavigation()
        library.$documents
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.reload() }
            .store(in: &cancellables)
    }

    private var query: String { searchController.searchBar.text ?? "" }

    private func configureTable() {
        tableView.backgroundColor = .clear
        tableView.separatorColor = Theme.Color.hairline
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 0)
        tableView.delegate = self
        tableView.accessibilityIdentifier = "library.list"
        view.addSubviews(tableView)
        tableView.pinEdges(to: view)
    }

    private func configureNavigation() {
        navigationController?.navigationBar.prefersLargeTitles = true
        let settings = UIAction(image: UIImage(systemName: "gearshape")) { [weak self] _ in
            guard let self else { return }
            delegate?.libraryDidRequestSettings(self)
        }
        navigationItem.rightBarButtonItem = UIBarButtonItem(primaryAction: settings)
        navigationItem.rightBarButtonItem?.accessibilityLabel = "Ajustes"
        navigationItem.rightBarButtonItem?.accessibilityIdentifier = "library.settings"
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Buscar"
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        configureToolbar()
    }

    private func configureToolbar() {
        countLabel.font = Theme.Font.caption
        countLabel.textColor = Theme.Color.ink2
        let compose = UIAction(image: UIImage(systemName: "square.and.pencil")) { [weak self] _ in
            guard let self else { return }
            delegate?.libraryDidRequestNewDocument(self)
        }
        let newDocument = UIBarButtonItem(primaryAction: compose)
        newDocument.accessibilityLabel = "Novo documento"
        newDocument.accessibilityIdentifier = "library.new"
        let spacer = UIBarButtonItem.flexibleSpace()
        toolbarItems = [spacer, UIBarButtonItem(customView: countLabel), spacer, newDocument]
        navigationController?.setToolbarHidden(false, animated: false)
    }

    private func makeDataSource() -> UITableViewDiffableDataSource<Int, UUID> {
        UITableViewDiffableDataSource(tableView: tableView) { [weak self] table, _, id in
            let cell = table.dequeueReusableCell(withIdentifier: "cell")
                ?? UITableViewCell(style: .default, reuseIdentifier: "cell")
            let meta = self?.library.documents.first { $0.id == id }
            var content = UIListContentConfiguration.subtitleCell()
            content.text = meta?.title
            content.textProperties.font = Theme.Font.serifTitle
            content.textProperties.color = Theme.Color.ink
            content.secondaryAttributedText = meta.map(Self.subtitle)
            content.textToSecondaryTextVerticalPadding = 3
            cell.contentConfiguration = content
            cell.backgroundColor = .clear
            return cell
        }
    }

    private static func subtitle(for meta: DocumentMeta) -> NSAttributedString {
        let text = NSMutableAttributedString(
            string: RelativeDateText.string(for: meta.modified),
            attributes: [.font: Theme.Font.note, .foregroundColor: Theme.Color.ink])
        let preview = meta.snippet.isEmpty ? "Vazio" : meta.snippet
        text.append(NSAttributedString(
            string: "  " + preview, attributes: [.font: Theme.Font.note, .foregroundColor: Theme.Color.ink2]))
        return text
    }

    private func reload() {
        let documents = library.filtered(by: query)
        var snapshot = NSDiffableDataSourceSnapshot<Int, UUID>()
        snapshot.appendSections([0])
        snapshot.appendItems(documents.map(\.id))
        snapshot.reconfigureItems(documents.map(\.id))
        dataSource.apply(snapshot, animatingDifferences: view.window != nil)
        tableView.backgroundView = documents.isEmpty ? makeEmptyState() : nil
        countLabel.text = Self.countText(library.documents.count)
        countLabel.sizeToFit()
    }

    private static func countText(_ count: Int) -> String {
        let device = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        return "\(count) \(count == 1 ? "documento" : "documentos") neste \(device)"
    }

    private func makeEmptyState() -> UIView {
        if query.isEmpty {
            return EmptyStateView(title: "Nenhum documento ainda",
                                  message: "Tudo o que você escreve fica neste aparelho, em arquivos Markdown.",
                                  actionTitle: "Novo documento") { [weak self] in
                guard let self else { return }
                delegate?.libraryDidRequestNewDocument(self)
            }
        }
        return EmptyStateView(title: "Nenhum resultado para “\(query)”", message: "Tente outra busca.")
    }
}

extension LibraryViewController: UITableViewDelegate, UISearchResultsUpdating {
    func updateSearchResults(for searchController: UISearchController) { reload() }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard let id = dataSource.itemIdentifier(for: indexPath) else { return }
        delegate?.library(self, didSelect: id)
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
        -> UISwipeActionsConfiguration? {
        guard let id = dataSource.itemIdentifier(for: indexPath) else { return nil }
        let delete = UIContextualAction(style: .destructive, title: "Apagar") { [weak self] _, _, done in
            guard let self else { return done(false) }
            delegate?.library(self, didRequestDelete: id)
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [delete])
    }

    func tableView(_ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath,
                   point: CGPoint) -> UIContextMenuConfiguration? {
        guard let id = dataSource.itemIdentifier(for: indexPath) else { return nil }
        return UIContextMenuConfiguration(actionProvider: { [weak self] _ in
            guard let self else { return nil }
            let rename = UIAction(title: "Renomear", image: UIImage(systemName: "pencil")) { _ in
                self.delegate?.library(self, didRequestRename: id)
            }
            let delete = UIAction(title: "Apagar", image: UIImage(systemName: "trash"), attributes: .destructive) { _ in
                self.delegate?.library(self, didRequestDelete: id)
            }
            return UIMenu(children: [rename, delete])
        })
    }
}
