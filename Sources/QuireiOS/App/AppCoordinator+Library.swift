// Library flow: opening, creating, renaming and deleting documents, and the settings sheet.

import QuireSettings
import SwiftUI
import UIKit

extension AppCoordinator: LibraryViewControllerDelegate {
    func library(_ controller: LibraryViewController, didSelect id: UUID) {
        open(id)
    }

    func libraryDidRequestNewDocument(_ controller: LibraryViewController) {
        environment.library.flush()
        open(environment.library.create().id)
    }

    func library(_ controller: LibraryViewController, didRequestRename id: UUID) {
        let current = environment.library.documents.first { $0.id == id }?.title ?? ""
        let alert = UIAlertController(title: "Renomear", message: nil, preferredStyle: .alert)
        alert.addTextField { $0.text = current }
        alert.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        alert.addAction(UIAlertAction(title: "Renomear", style: .default) { [weak self, weak alert] _ in
            self?.environment.library.rename(id, to: alert?.textFields?.first?.text ?? "")
        })
        presenter.present(alert, animated: true)
    }

    func library(_ controller: LibraryViewController, didRequestDelete id: UUID) {
        let title = environment.library.documents.first { $0.id == id }?.title ?? "Este documento"
        let alert = UIAlertController(title: "Apagar documento?",
                                      message: "“\(title)” e a conversa dele com o assistente serão apagados.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        alert.addAction(UIAlertAction(title: "Apagar", style: .destructive) { [weak self] _ in
            guard let self else { return }
            environment.library.delete(id)
            if openID == id { closeDocument() }
        })
        presenter.present(alert, animated: true)
    }

    func libraryDidRequestSettings(_ controller: LibraryViewController) {
        let viewModel = SettingsViewModel(settings: environment.settings)
        let hosting = UIHostingController(rootView: SettingsView(settings: viewModel, sync: environment.sync, onDone: {}))
        let navigation = UINavigationController(rootViewController: hosting)
        hosting.rootView.onDone = { [weak self, weak navigation] in
            self?.environment.assistant.reloadProvider()
            navigation?.dismiss(animated: true)
        }
        presenter.present(navigation, animated: true)
    }

    func libraryDidRequestNewFolder(_ controller: LibraryViewController) {
        let folder = environment.library.createFolder(name: "Nova pasta")
        library(controller, didRequestRenameFolder: folder.id)
    }

    func library(_ controller: LibraryViewController, didRequestRenameFolder id: UUID) {
        let current = environment.library.folders.first { $0.id == id }?.name ?? ""
        let alert = UIAlertController(title: "Renomear pasta", message: nil, preferredStyle: .alert)
        alert.addTextField { $0.text = current }
        alert.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        alert.addAction(UIAlertAction(title: "Renomear", style: .default) { [weak self, weak alert] _ in
            self?.environment.library.renameFolder(id, to: alert?.textFields?.first?.text ?? "")
        })
        presenter.present(alert, animated: true)
    }

    func library(_ controller: LibraryViewController, didRequestDeleteFolder id: UUID) {
        let name = environment.library.folders.first { $0.id == id }?.name ?? "Esta pasta"
        let alert = UIAlertController(title: "Apagar “\(name)”?",
                                      message: "Os documentos dentro dela não são apagados — voltam para fora de pastas.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancelar", style: .cancel))
        alert.addAction(UIAlertAction(title: "Apagar pasta", style: .destructive) { [weak self] _ in
            self?.environment.library.deleteFolder(id)
        })
        presenter.present(alert, animated: true)
    }
}
