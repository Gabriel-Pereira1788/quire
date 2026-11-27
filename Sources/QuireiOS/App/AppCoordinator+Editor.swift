// Editor flow: the assistant sheet, the review sheet and the alerts they can raise.

import QuireAssistant
import QuireDomain
import UIKit

extension AppCoordinator {
    var presenter: UIViewController {
        var top: UIViewController = split
        while let next = top.presentedViewController { top = next }
        return top
    }

    func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .cancel))
        presenter.present(alert, animated: true)
    }

    func showAssistant() {
        guard assistantNav == nil else { return }
        split.view.endEditing(true)
        let controller = AssistantViewController(assistant: environment.assistant, connectivity: connectivity)
        controller.delegate = self
        let navigation = UINavigationController(rootViewController: controller)
        if let sheet = navigation.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.largestUndimmedDetentIdentifier = .medium
            sheet.prefersGrabberVisible = true
        }
        assistantNav = navigation
        presenter.present(navigation, animated: true)
    }

    func showCompare(_ proposal: Proposal) {
        let controller = CompareViewController(proposal: proposal)
        controller.delegate = self
        let navigation = UINavigationController(rootViewController: controller)
        if split.traitCollection.horizontalSizeClass == .regular {
            navigation.modalPresentationStyle = .formSheet
            navigation.preferredContentSize = CGSize(width: 820, height: 720)
        }
        presenter.present(navigation, animated: true)
    }
}

extension AppCoordinator: EditorViewControllerDelegate {
    func editor(_ editor: EditorViewController, didChoose action: SelectionAction, passage: String, range: NSRange) {
        flow.perform(action, passage: passage, range: range)
    }

    func editorDidRequestAssistant(_ editor: EditorViewController) {
        showAssistant()
    }
}

extension AppCoordinator: AssistantViewControllerDelegate {
    func assistantDidRequestSend(_ controller: AssistantViewController) {
        flow.sendDraft()
    }

    func assistant(_ controller: AssistantViewController, didRequestReview proposal: Proposal) {
        showCompare(proposal)
    }

    func assistantDidRequestClose(_ controller: AssistantViewController) {
        controller.dismiss(animated: true)
    }
}

extension AppCoordinator: CompareViewControllerDelegate {
    func compare(_ controller: CompareViewController, didApply proposal: Proposal, revised: String) {
        if flow.apply(proposal, revised: revised) { controller.dismiss(animated: true) }
    }

    func compare(_ controller: CompareViewController, didDiscard proposal: Proposal) {
        flow.discard(proposal)
        controller.dismiss(animated: true)
    }
}
