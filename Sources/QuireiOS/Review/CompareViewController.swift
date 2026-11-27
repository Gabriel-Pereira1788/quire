// Review before applying: inline changes, the original, or the proposal (editable on request).
// Nothing touches the document until Aplicar.

import QuireDomain
import UIKit

@MainActor
protocol CompareViewControllerDelegate: AnyObject {
    func compare(_ controller: CompareViewController, didApply proposal: Proposal, revised: String)
    func compare(_ controller: CompareViewController, didDiscard proposal: Proposal)
}

final class CompareViewController: UIViewController {
    weak var delegate: CompareViewControllerDelegate?

    private enum Mode: Int { case inline, original, proposal }

    private let proposal: Proposal
    private let modeControl = UISegmentedControl(items: ["Em linha", "Original", "Proposta"])
    private let textView = UITextView()
    private let legend = UILabel()
    private var revised: String
    private var isEditingProposal = false
    private lazy var editButton = Components.button("Editar antes", kind: .secondary, height: 48) { [weak self] in
        self?.toggleEditing()
    }

    init(proposal: Proposal) {
        self.proposal = proposal
        revised = proposal.revised
        super.init(nibName: nil, bundle: nil)
        title = "Revisar proposta"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.Color.paper
        let close = UIAction { [weak self] _ in self?.dismiss(animated: true) }
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: close)
        modeControl.selectedSegmentIndex = 0
        modeControl.addAction(UIAction { [weak self] _ in self?.refresh() }, for: .valueChanged)
        textView.isEditable = false
        textView.backgroundColor = Theme.Color.card
        textView.layer.cornerRadius = 14
        textView.layer.borderWidth = 1
        textView.layer.borderColor = Theme.Color.hairline.cgColor
        textView.textContainerInset = UIEdgeInsets(top: 18, left: 12, bottom: 18, right: 12)
        textView.delegate = self
        textView.accessibilityIdentifier = "compare.text"
        layout()
        refresh()
    }

    private func layout() {
        let chip = UIStackView(axis: .horizontal, spacing: 0, views: [IntentChipView(kind: proposal.intent), UIView()])
        let notes = UILabel()
        notes.numberOfLines = 0
        notes.font = Theme.Font.voice
        notes.textColor = Theme.Color.pencil
        notes.text = proposal.notes.joined(separator: " ")
        notes.isHidden = proposal.notes.isEmpty
        legend.font = Theme.Font.caption
        legend.textColor = Theme.Color.ink2
        let parts = [modeControl, chip, notes, textView, legend, footer()]
        let stack = UIStackView(axis: .vertical, spacing: 12, views: parts)
        stack.setCustomSpacing(20, after: legend)
        view.addSubviews(stack)
        stack.pinEdges(to: view.safeAreaLayoutGuide)
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 8, left: 20, bottom: 12, right: 20)
        textView.setContentHuggingPriority(.defaultLow, for: .vertical)
    }

    private func footer() -> UIView {
        let note = UILabel()
        note.font = Theme.Font.caption
        note.textColor = Theme.Color.ink2
        note.textAlignment = .center
        note.text = "Aplicar muda só este trecho, e dá para desfazer."
        let apply = Components.button("Aplicar", kind: .primary, height: 50) { [weak self] in
            guard let self else { return }
            delegate?.compare(self, didApply: proposal, revised: revised)
        }
        apply.accessibilityIdentifier = "compare.apply"
        let discard = Components.button("Descartar", kind: .quiet, height: 48) { [weak self] in
            guard let self else { return }
            delegate?.compare(self, didDiscard: proposal)
        }
        let row = UIStackView(axis: .horizontal, spacing: 8, views: [editButton, discard])
        row.distribution = .fillEqually
        return UIStackView(axis: .vertical, spacing: 8, views: [note, apply, row])
    }

    private func toggleEditing() {
        isEditingProposal.toggle()
        if isEditingProposal { modeControl.selectedSegmentIndex = Mode.proposal.rawValue }
        refresh()
    }

    private func refresh() {
        let mode = Mode(rawValue: modeControl.selectedSegmentIndex) ?? .inline
        textView.isEditable = isEditingProposal && mode == .proposal
        switch mode {
        case .inline: textView.attributedText = DiffRenderer.render(original: proposal.original, revised: revised)
        case .original: textView.attributedText = DiffRenderer.plain(proposal.original, color: Theme.Color.ink)
        case .proposal: textView.attributedText = DiffRenderer.plain(revised, color: Theme.Color.pencil)
        }
        let swaps = DiffRenderer.changeCount(original: proposal.original, revised: revised)
        legend.text = "\(swaps) \(swaps == 1 ? "troca" : "trocas") · Sai tachado · Entra sublinhado"
        legend.isHidden = mode != .inline
        editButton.configuration?.attributedTitle = AttributedString(
            isEditingProposal ? "Concluir edição" : "Editar antes",
            attributes: AttributeContainer([.font: Theme.Font.bodyStrong]))
        if textView.isEditable { textView.becomeFirstResponder() } else { textView.resignFirstResponder() }
    }
}

extension CompareViewController: UITextViewDelegate {
    func textViewDidChange(_ textView: UITextView) {
        revised = textView.text
    }
}
