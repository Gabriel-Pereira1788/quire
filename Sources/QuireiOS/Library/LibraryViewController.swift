// The document list: search, create, rename and delete, plus flat folders shown inline
// (chevron + folder glyph, like an IDE's file navigator) with drag-and-drop to move
// documents in and out. Presentation only; state lives in the view model.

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
    func libraryDidRequestNewFolder(_ controller: LibraryViewController)
    func library(_ controller: LibraryViewController, didRequestRenameFolder id: UUID)
    func library(_ controller: LibraryViewController, didRequestDeleteFolder id: UUID)
}

final class LibraryViewController: UIViewController {
    weak var delegate: LibraryViewControllerDelegate?

    /// One row in the flat (non-nested) tree: a folder header, or a document — indented
    /// one level when it's inside a folder, flush with the margin at the root.
    private enum Row: Hashable {
        case folder(UUID)
        case document(UUID)
    }

    private let library: DocumentListViewModel
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let searchController = UISearchController(searchResultsController: nil)
    private let countLabel = UILabel()
    private var cancellables = Set<AnyCancellable>()
    private var collapsedFolders: Set<UUID> = []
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
            .combineLatest(library.$folders)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _ in self?.reload() }
            .store(in: &cancellables)
    }

    private var query: String { searchController.searchBar.text ?? "" }

    private func configureTable() {
        tableView.backgroundColor = .clear
        tableView.separatorColor = Theme.Color.hairline
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 0)
        tableView.delegate = self
        tableView.dragDelegate = self
        tableView.dropDelegate = self
        tableView.dragInteractionEnabled = true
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
        let newFolderAction = UIAction(image: UIImage(systemName: "folder.badge.plus")) { [weak self] _ in
            guard let self else { return }
            delegate?.libraryDidRequestNewFolder(self)
        }
        let newFolder = UIBarButtonItem(primaryAction: newFolderAction)
        newFolder.accessibilityLabel = "Nova pasta"
        newFolder.accessibilityIdentifier = "library.newFolder"
        let spacer = UIBarButtonItem.flexibleSpace()
        toolbarItems = [spacer, UIBarButtonItem(customView: countLabel), spacer, newFolder, newDocument]
        navigationController?.setToolbarHidden(false, animated: false)
    }

    private func makeDataSource() -> UITableViewDiffableDataSource<Int, Row> {
        UITableViewDiffableDataSource(tableView: tableView) { [weak self] table, _, row in
            guard let self else { return UITableViewCell() }
            switch row {
            case .folder(let id):
                let cell = table.dequeueReusableCell(withIdentifier: "folder") as? FolderCell
                    ?? FolderCell(style: .default, reuseIdentifier: "folder")
                if let folder = library.folders.first(where: { $0.id == id }) {
                    cell.configure(folder, isExpanded: !collapsedFolders.contains(id))
                }
                return cell
            case .document(let id):
                let cell = table.dequeueReusableCell(withIdentifier: "cell")
                    ?? UITableViewCell(style: .default, reuseIdentifier: "cell")
                let meta = library.documents.first { $0.id == id }
                var content = UIListContentConfiguration.subtitleCell()
                content.text = meta?.title
                content.textProperties.font = Theme.Font.serifTitle
                content.textProperties.color = Theme.Color.ink
                content.secondaryAttributedText = meta.map(Self.subtitle)
                content.textToSecondaryTextVerticalPadding = 3
                cell.contentConfiguration = content
                cell.backgroundColor = .clear
                cell.indentationLevel = meta?.folderID != nil ? 1 : 0
                cell.indentationWidth = 20
                return cell
            }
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

    /// Flat visible rows: each folder, its documents when expanded, then the ones with no
    /// folder — mirrors the macOS sidebar's order so the two feel like the same feature.
    private func visibleRows() -> [Row] {
        guard query.isEmpty else { return library.filtered(by: query).map { .document($0.id) } }
        var rows: [Row] = []
        for folder in library.folders {
            rows.append(.folder(folder.id))
            if !collapsedFolders.contains(folder.id) {
                rows += library.documents.filter { $0.folderID == folder.id }.map { .document($0.id) }
            }
        }
        rows += library.documents.filter { $0.folderID == nil }.map { .document($0.id) }
        return rows
    }

    private func reload() {
        let rows = visibleRows()
        var snapshot = NSDiffableDataSourceSnapshot<Int, Row>()
        snapshot.appendSections([0])
        snapshot.appendItems(rows)
        snapshot.reconfigureItems(rows)
        dataSource.apply(snapshot, animatingDifferences: view.window != nil)
        let isEmpty = query.isEmpty ? library.documents.isEmpty : rows.isEmpty
        tableView.backgroundView = isEmpty ? makeEmptyState() : nil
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
        switch dataSource.itemIdentifier(for: indexPath) {
        case .document(let id):
            delegate?.library(self, didSelect: id)
        case .folder(let id):
            tableView.deselectRow(at: indexPath, animated: true)
            if collapsedFolders.contains(id) { collapsedFolders.remove(id) } else { collapsedFolders.insert(id) }
            reload()
        case nil:
            break
        }
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
        -> UISwipeActionsConfiguration? {
        switch dataSource.itemIdentifier(for: indexPath) {
        case .document(let id):
            let delete = UIContextualAction(style: .destructive, title: "Apagar") { [weak self] _, _, done in
                guard let self else { return done(false) }
                delegate?.library(self, didRequestDelete: id)
                done(true)
            }
            return UISwipeActionsConfiguration(actions: [delete])
        case .folder(let id):
            let delete = UIContextualAction(style: .destructive, title: "Apagar pasta") { [weak self] _, _, done in
                guard let self else { return done(false) }
                delegate?.library(self, didRequestDeleteFolder: id)
                done(true)
            }
            return UISwipeActionsConfiguration(actions: [delete])
        case nil:
            return nil
        }
    }

    func tableView(_ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath,
                   point: CGPoint) -> UIContextMenuConfiguration? {
        switch dataSource.itemIdentifier(for: indexPath) {
        case .document(let id):
            return documentMenu(for: id)
        case .folder(let id):
            return folderMenu(for: id)
        case nil:
            return nil
        }
    }

    private func documentMenu(for id: UUID) -> UIContextMenuConfiguration {
        UIContextMenuConfiguration(actionProvider: { [weak self] _ in
            guard let self else { return nil }
            let rename = UIAction(title: "Renomear", image: UIImage(systemName: "pencil")) { _ in
                self.delegate?.library(self, didRequestRename: id)
            }
            var children: [UIMenuElement] = [rename]
            if !library.folders.isEmpty {
                // A flat action sheet, not a nested UIMenu submenu: nested context-menu
                // submenus have a real, observed reliability problem on this iOS version
                // (the dismissal animation can stall for tens of seconds, occasionally
                // dropping the tap) — UIAlertController has none of that.
                let move = UIAction(title: "Mover para", image: UIImage(systemName: "folder")) { _ in
                    self.presentMoveSheet(for: id)
                }
                children.append(move)
            }
            let delete = UIAction(title: "Apagar", image: UIImage(systemName: "trash"), attributes: .destructive) { _ in
                self.delegate?.library(self, didRequestDelete: id)
            }
            children.append(delete)
            return UIMenu(children: children)
        })
    }

    private func presentMoveSheet(for id: UUID) {
        let sheet = UIAlertController(title: "Mover para", message: nil, preferredStyle: .actionSheet)
        let currentFolderID = library.documents.first { $0.id == id }?.folderID
        if currentFolderID != nil {
            sheet.addAction(UIAlertAction(title: "Sem pasta", style: .default) { [weak self] _ in
                self?.library.move(id, to: nil)
            })
        }
        for folder in library.folders where folder.id != currentFolderID {
            sheet.addAction(UIAlertAction(title: folder.name, style: .default) { [weak self] _ in
                self?.library.move(id, to: folder.id)
            })
        }
        sheet.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = tableView
        }
        present(sheet, animated: true)
    }

    private func folderMenu(for id: UUID) -> UIContextMenuConfiguration {
        UIContextMenuConfiguration(actionProvider: { [weak self] _ in
            guard let self else { return nil }
            let rename = UIAction(title: "Renomear", image: UIImage(systemName: "pencil")) { _ in
                self.delegate?.library(self, didRequestRenameFolder: id)
            }
            let delete = UIAction(title: "Apagar pasta", image: UIImage(systemName: "trash"),
                                  attributes: .destructive) { _ in
                self.delegate?.library(self, didRequestDeleteFolder: id)
            }
            return UIMenu(children: [rename, delete])
        })
    }
}

extension LibraryViewController: UITableViewDragDelegate, UITableViewDropDelegate {
    func tableView(_ tableView: UITableView, itemsForBeginning session: UIDragSession,
                   at indexPath: IndexPath) -> [UIDragItem] {
        guard case .document(let id)? = dataSource.itemIdentifier(for: indexPath) else { return [] }
        let item = UIDragItem(itemProvider: NSItemProvider(object: id.uuidString as NSString))
        item.localObject = id
        return [item]
    }

    func tableView(_ tableView: UITableView, canHandle session: UIDropSession) -> Bool {
        session.localDragSession != nil
    }

    func tableView(_ tableView: UITableView, dropSessionDidUpdate session: UIDropSession,
                   withDestinationIndexPath destinationIndexPath: IndexPath?) -> UITableViewDropProposal {
        guard let destinationIndexPath, dataSource.itemIdentifier(for: destinationIndexPath) != nil else {
            return UITableViewDropProposal(operation: .forbidden)
        }
        return UITableViewDropProposal(operation: .move, intent: .insertIntoDestinationIndexPath)
    }

    func tableView(_ tableView: UITableView, performDropWith coordinator: UITableViewDropCoordinator) {
        guard let destinationIndexPath = coordinator.destinationIndexPath,
              let row = dataSource.itemIdentifier(for: destinationIndexPath) else { return }
        let targetFolderID: UUID?
        switch row {
        case .folder(let id): targetFolderID = id
        case .document(let docID): targetFolderID = library.documents.first { $0.id == docID }?.folderID
        }
        for dragItem in coordinator.items {
            guard let draggedID = dragItem.dragItem.localObject as? UUID else { continue }
            library.move(draggedID, to: targetFolderID)
        }
    }
}
