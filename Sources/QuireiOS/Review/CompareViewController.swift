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
    private let proposalView = UITextView()
    private let legend = UILabel()
    private var revised: String
    private var isEditingProposal = false
    private var laidOutSideBySide: Bool?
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
        styleCard(textView, id: "compare.text")
        styleCard(proposalView, id: "compare.proposal")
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
        let columns = UIStackView(axis: .horizontal, spacing: 12, views: [textView, proposalView])
        columns.distribution = .fillEqually
        let parts = [modeControl, chip, notes, columns, legend, footer()]
        let stack = UIStackView(axis: .vertical, spacing: 12, views: parts)
        stack.setCustomSpacing(20, after: legend)
        view.addSubviews(stack)
        stack.pinEdges(to: view.safeAreaLayoutGuide)
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 8, left: 20, bottom: 12, right: 20)
        textView.setContentHuggingPriority(.defaultLow, for: .vertical)
    }

    private func styleCard(_ card: UITextView, id: String) {
        card.isEditable = false
        card.backgroundColor = Theme.Color.card
        card.layer.cornerRadius = 14
        card.layer.borderWidth = 1
        card.layer.borderColor = Theme.Color.hairline.cgColor
        card.textContainerInset = UIEdgeInsets(top: 18, left: 12, bottom: 18, right: 12)
        card.delegate = self
        card.accessibilityIdentifier = id
        card.setContentHuggingPriority(.defaultLow, for: .vertical)
    }

    private var legendText: String {
        let swaps = DiffRenderer.changeCount(original: proposal.original, revised: revised)
        return "\(swaps) \(swaps == 1 ? "troca" : "trocas") · Sai tachado · Entra sublinhado"
    }

    /// Sheets report a compact size class even on iPad, so the layout follows the real width.
    private var isSideBySide: Bool { view.bounds.width >= 700 }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard isSideBySide != laidOutSideBySide else { return }
        laidOutSideBySide = isSideBySide
        refresh()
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
        if isEditingProposal && !isSideBySide { modeControl.selectedSegmentIndex = Mode.proposal.rawValue }
        refresh()
    }

    private func refresh() {
        legend.text = legendText
        editButton.configuration?.attributedTitle = AttributedString(
            isEditingProposal ? "Concluir edição" : "Editar antes",
            attributes: AttributeContainer([.font: Theme.Font.bodyStrong]))
        modeControl.isHidden = isSideBySide
        proposalView.isHidden = !isSideBySide
        if isSideBySide { showSideBySide() } else { showSingle() }
    }

    private func showSideBySide() {
        legend.isHidden = false
        textView.isEditable = false
        proposalView.isEditable = isEditingProposal
        let sides = DiffRenderer.renderSides(original: proposal.original, revised: revised)
        textView.attributedText = sides.original
        if isEditingProposal {
            if proposalView.text != revised {
                proposalView.attributedText = DiffRenderer.plain(revised, color: Theme.Color.pencil)
            }
            proposalView.becomeFirstResponder()
        } else {
            proposalView.attributedText = sides.proposal
            proposalView.resignFirstResponder()
        }
    }

    private func showSingle() {
        let mode = Mode(rawValue: modeControl.selectedSegmentIndex) ?? .inline
        textView.isEditable = isEditingProposal && mode == .proposal
        switch mode {
        case .inline: textView.attributedText = DiffRenderer.render(original: proposal.original, revised: revised)
        case .original: textView.attributedText = DiffRenderer.plain(proposal.original, color: Theme.Color.ink)
        case .proposal: textView.attributedText = DiffRenderer.plain(revised, color: Theme.Color.pencil)
        }
        legend.isHidden = mode != .inline
        if textView.isEditable { textView.becomeFirstResponder() } else { textView.resignFirstResponder() }
    }
}

extension CompareViewController: UITextViewDelegate {
    func textViewDidChange(_ textView: UITextView) {
        revised = textView.text
        if isSideBySide {
            let sides = DiffRenderer.renderSides(original: proposal.original, revised: revised)
            self.textView.attributedText = sides.original
            legend.text = legendText
        }
    }
}
