// Line-level diff, shown like a code diff: what goes away, what comes in, and the lines around.

import Foundation

public enum LineDiff {
    public struct Line: Equatable, Sendable {
        public var op: WordDiff.Op
        public var text: String

        public init(op: WordDiff.Op, text: String) {
            self.op = op
            self.text = text
        }
    }

    public static func diff(_ original: String, _ revised: String) -> [Line] {
        let old = lines(original), new = lines(revised)
        var lcs = Array(repeating: Array(repeating: 0, count: new.count + 1), count: old.count + 1)
        for row in stride(from: old.count - 1, through: 0, by: -1) {
            for column in stride(from: new.count - 1, through: 0, by: -1) {
                lcs[row][column] = old[row] == new[column]
                    ? lcs[row + 1][column + 1] + 1
                    : max(lcs[row + 1][column], lcs[row][column + 1])
            }
        }
        var out: [Line] = []
        var row = 0, column = 0
        while row < old.count && column < new.count {
            if old[row] == new[column] {
                out.append(Line(op: .same, text: old[row])); row += 1; column += 1
            } else if lcs[row + 1][column] >= lcs[row][column + 1] {
                out.append(Line(op: .removed, text: old[row])); row += 1
            } else {
                out.append(Line(op: .inserted, text: new[column])); column += 1
            }
        }
        out += old[row...].map { Line(op: .removed, text: $0) }
        out += new[column...].map { Line(op: .inserted, text: $0) }
        return out
    }

    /// Unchanged lines far from any change are folded away; `context` lines stay on each side.
    public static func visible(_ lines: [Line], context: Int = 1) -> [Line] {
        let changed = lines.indices.filter { lines[$0].op != .same }
        return lines.indices.compactMap { index in
            changed.contains { abs($0 - index) <= context } ? lines[index] : nil
        }
    }

    private static func lines(_ text: String) -> [String] {
        text.isEmpty ? [] : text.components(separatedBy: "\n")
    }
}
