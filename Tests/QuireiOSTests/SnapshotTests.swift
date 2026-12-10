// Visual regression tests for the four views the resume checklist calls out: the diff
// rendering, the proposal card, the chat cell and the formatting bar. Two fixed widths —
// iPhone 17 portrait and iPad 11" portrait — so a screen-size regression shows up without
// needing two simulators running at once; the simulator itself still has to be a fixed
// one (QUIRE_IOS_SIMULATOR / Fastfile default "iPhone 17") for font hinting and subpixel
// rendering to stay identical between recording and verifying.

import QuireDomain
import SnapshotTesting
import UIKit
import XCTest
@testable import Quire

private let phoneWidth: CGFloat = 393   // iPhone 17 portrait, points
private let padWidth: CGFloat = 744     // iPad 11" portrait, one split-view column, points

@MainActor
private func fittedSize(_ view: UIView, width: CGFloat) -> CGSize {
    view.translatesAutoresizingMaskIntoConstraints = true
    view.frame = CGRect(x: 0, y: 0, width: width, height: 0)
    let height = view.systemLayoutSizeFitting(
        CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
        withHorizontalFittingPriority: .required,
        verticalFittingPriority: .fittingSizeLevel
    ).height
    return CGSize(width: width, height: max(height, 1))
}

@MainActor
private func assertFittedSnapshot(_ view: UIView, width: CGFloat, file: StaticString = #filePath,
                                  line: UInt = #line, testName: String = #function) {
    assertSnapshot(of: view, as: .image(size: fittedSize(view, width: width)),
                  named: width == phoneWidth ? "phone" : "pad", file: file, testName: testName, line: line)
}

@MainActor
final class DiffRendererSnapshotTests: XCTestCase {
    private func diffLabel() -> UILabel {
        let label = UILabel()
        label.numberOfLines = 0
        label.attributedText = DiffRenderer.render(
            original: "Some friction is where the thinking actually happens.",
            revised: "Some friction is where thinking happens, quietly, and clearly."
        )
        return label
    }

    func test_render_phone() { assertFittedSnapshot(diffLabel(), width: phoneWidth) }
    func test_render_pad() { assertFittedSnapshot(diffLabel(), width: padWidth) }
}

@MainActor
final class ProposalCardViewSnapshotTests: XCTestCase {
    private func card() -> ProposalCardView {
        let proposal = Proposal(
            id: UUID(), action: "improve", location: 0, length: 0,
            original: "The old sentence was fine but a little long winded.",
            revised: "The old sentence was fine but concise.",
            notes: ["Cut filler words"], intentRaw: "improves", status: .pending, isDemo: false
        )
        let view = ProposalCardView()
        view.configure(proposal) {}
        return view
    }

    func test_pending_phone() { assertFittedSnapshot(card(), width: phoneWidth) }
    func test_pending_pad() { assertFittedSnapshot(card(), width: padWidth) }
}

@MainActor
final class MessageCellSnapshotTests: XCTestCase {
    private func assistantCell() -> MessageCell {
        let message = ChatMessage(
            id: UUID(), role: .assistant,
            text: "This passage reads clearly. One idea you might add: "
                + "*a concrete example* would make the claim land harder.",
            quote: "Some friction is where thinking actually happens.",
            isDemo: false, date: Date(timeIntervalSince1970: 0)
        )
        let cell = MessageCell(style: .default, reuseIdentifier: nil)
        cell.configure(message) { _ in }
        return cell
    }

    func test_assistantMessage_phone() { assertFittedSnapshot(assistantCell(), width: phoneWidth) }
    func test_assistantMessage_pad() { assertFittedSnapshot(assistantCell(), width: padWidth) }
}

@MainActor
final class FormattingBarSnapshotTests: XCTestCase {
    private func bar() -> FormattingBar {
        let bar = FormattingBar()
        bar.frame = CGRect(x: 0, y: 0, width: phoneWidth, height: 46)
        return bar
    }

    func test_bar_phone() {
        let view = bar()
        view.frame = CGRect(x: 0, y: 0, width: phoneWidth, height: 46)
        assertSnapshot(of: view, as: .image(size: CGSize(width: phoneWidth, height: 46)), named: "phone")
    }

    func test_bar_pad() {
        let view = bar()
        view.frame = CGRect(x: 0, y: 0, width: padWidth, height: 46)
        assertSnapshot(of: view, as: .image(size: CGSize(width: padWidth, height: 46)), named: "pad")
    }
}
