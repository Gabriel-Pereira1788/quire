// The document list: search, create, rename and delete. Presentation only; state lives in the view model.

import Combine
import QuireDocuments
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
    private var cancellables = Set<AnyCancellable>()
    private lazy var dataSource = makeDataSource()

    init(library: DocumentListViewModel) {
        self.library = library
        super.init(nibName: nil, bundle: nil)
        title = "Quire"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.Color.sidebar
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
        tableView.separatorColor = Theme.Color.border
        tableView.delegate = self
        tableView.accessibilityIdentifier = "library.list"
        view.addSubviews(tableView)
        tableView.pinEdges(to: view)
    }

    private func configureNavigation() {
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .add, primaryAction: UIAction { [weak self] _ in
            guard let self else { return }
            delegate?.libraryDidRequestNewDocument(self)
        })
        navigationItem.rightBarButtonItem?.accessibilityIdentifier = "library.new"
        navigationItem.leftBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "gearshape"),
                                                           primaryAction: UIAction { [weak self] _ in
            guard let self else { return }
            delegate?.libraryDidRequestSettings(self)
        })
        navigationItem.leftBarButtonItem?.accessibilityIdentifier = "library.settings"
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
    }

    private func makeDataSource() -> UITableViewDiffableDataSource<Int, UUID> {
        UITableViewDiffableDataSource(tableView: tableView) { [weak self] table, _, id in
            let cell = table.dequeueReusableCell(withIdentifier: "cell")
                ?? UITableViewCell(style: .default, reuseIdentifier: "cell")
            let meta = self?.library.documents.first { $0.id == id }
            var content = UIListContentConfiguration.subtitleCell()
            content.text = meta?.title
            content.secondaryText = meta?.snippet.isEmpty == false ? meta?.snippet : "Empty"
            content.textProperties.font = Theme.Font.bodyStrong
            content.textProperties.color = Theme.Color.textPrimary
            content.secondaryTextProperties.font = Theme.Font.caption
            content.secondaryTextProperties.color = Theme.Color.textTertiary
            cell.contentConfiguration = content
            cell.backgroundColor = .clear
            return cell
        }
    }

    private func reload() {
        let documents = library.filtered(by: query)
        var snapshot = NSDiffableDataSourceSnapshot<Int, UUID>()
        snapshot.appendSections([0])
        snapshot.appendItems(documents.map(\.id))
        snapshot.reconfigureItems(documents.map(\.id))
        dataSource.apply(snapshot, animatingDifferences: view.window != nil)
        tableView.backgroundView = documents.isEmpty ? makeEmptyState() : nil
    }

    private func makeEmptyState() -> UIView {
        if query.isEmpty {
            return EmptyStateView(title: "No documents yet",
                                  message: "Everything you write stays on this device, as plain Markdown files.",
                                  actionTitle: "New Document") { [weak self] in
                guard let self else { return }
                delegate?.libraryDidRequestNewDocument(self)
            }
        }
        return EmptyStateView(title: "No matches for “\(query)”", message: "Try a different search.")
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
        let delete = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, done in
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
            let rename = UIAction(title: "Rename", image: UIImage(systemName: "pencil")) { _ in
                self.delegate?.library(self, didRequestRename: id)
            }
            let delete = UIAction(title: "Delete", image: UIImage(systemName: "trash"), attributes: .destructive) { _ in
                self.delegate?.library(self, didRequestDelete: id)
            }
            return UIMenu(children: [rename, delete])
        })
    }
}
