// Review-before-apply: word-level changes, an editable proposal, and Apply / Discard.
// Nothing touches the document until Apply.

import QuireDomain
import UIKit

@MainActor
protocol CompareViewControllerDelegate: AnyObject {
    func compare(_ controller: CompareViewController, didApply proposal: Proposal, revised: String)
    func compare(_ controller: CompareViewController, didDiscard proposal: Proposal)
}

final class CompareViewController: UIViewController {
    weak var delegate: CompareViewControllerDelegate?

    private let proposal: Proposal
    private let modeControl = UISegmentedControl(items: ["Changes", "Edit"])
    private let diffView = UITextView()
    private let editView = UITextView()

    init(proposal: Proposal) {
        self.proposal = proposal
        super.init(nibName: nil, bundle: nil)
        title = "Review change"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.Color.menu
        modeControl.selectedSegmentIndex = 0
        modeControl.addAction(UIAction { [weak self] _ in self?.refresh() }, for: .valueChanged)
        navigationItem.titleView = modeControl
        configure(diffView, editable: false)
        configure(editView, editable: true)
        editView.text = proposal.revised
        editView.font = Theme.Font.serif
        layout()
        refresh()
    }

    private func configure(_ textView: UITextView, editable: Bool) {
        textView.isEditable = editable
        textView.backgroundColor = Theme.Color.field
        textView.textColor = Theme.Color.textPrimary
        textView.layer.cornerRadius = 10
        textView.textContainerInset = UIEdgeInsets(top: 14, left: 12, bottom: 14, right: 12)
        textView.accessibilityIdentifier = editable ? "compare.edit" : "compare.diff"
    }

    private func layout() {
        let notes = UILabel()
        notes.numberOfLines = 0
        notes.font = Theme.Font.caption
        notes.textColor = Theme.Color.textSecondary
        notes.text = ([proposal.intent.title] + proposal.notes).joined(separator: "\n• ")
        let discard = Components.button("Discard") { [weak self] in
            guard let self else { return }
            delegate?.compare(self, didDiscard: proposal)
        }
        let apply = Components.button("Apply change", kind: .primary) { [weak self] in
            guard let self else { return }
            delegate?.compare(self, didApply: proposal, revised: editView.text)
        }
        apply.accessibilityIdentifier = "compare.apply"
        let buttons = UIStackView(axis: .horizontal, spacing: 12, views: [discard, apply])
        buttons.distribution = .fillEqually
        let content = UIView()
        content.addSubviews(diffView, editView)
        diffView.pinEdges(to: content)
        editView.pinEdges(to: content)
        let stack = UIStackView(axis: .vertical, spacing: 12, views: [notes, content, buttons])
        view.addSubviews(stack)
        stack.pinEdges(to: view.layoutMarginsGuide)
        content.heightAnchor.constraint(greaterThanOrEqualToConstant: 180).isActive = true
    }

    private func refresh() {
        let editing = modeControl.selectedSegmentIndex == 1
        editView.isHidden = !editing
        diffView.isHidden = editing
        if !editing {
            diffView.attributedText = DiffRenderer.render(original: proposal.original, revised: editView.text)
        }
    }
}
