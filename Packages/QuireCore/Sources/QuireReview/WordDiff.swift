import Foundation

/// Word-level diff (LCS over word and whitespace tokens) for the compare view.
public enum WordDiff {
    public enum Op: Equatable, Sendable { case same, removed, inserted }
    public struct Segment: Equatable, Sendable {
        public var op: Op
        public var text: String

        public init(op: Op, text: String) {
            self.op = op
            self.text = text
        }
    }

    public static func tokenize(_ text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var currentIsSpace: Bool?
        for char in text {
            let isSpace = char.isWhitespace
            if let wasSpace = currentIsSpace, wasSpace != isSpace {
                tokens.append(current); current = ""
            }
            current.append(char)
            currentIsSpace = isSpace
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    public static func diff(_ original: String, _ revised: String) -> [Segment] {
        let old = tokenize(original), new = tokenize(revised)
        let oldCount = old.count, newCount = new.count
        // LCS table (passages are short — paragraphs — so O(oldCount·newCount) is fine).
        var lcs = Array(repeating: Array(repeating: 0, count: newCount + 1), count: oldCount + 1)
        if oldCount > 0 && newCount > 0 {
            for row in stride(from: oldCount - 1, through: 0, by: -1) {
                for column in stride(from: newCount - 1, through: 0, by: -1) {
                    lcs[row][column] = old[row] == new[column]
                        ? lcs[row + 1][column + 1] + 1
                        : max(lcs[row + 1][column], lcs[row][column + 1])
                }
            }
        }
        var out: [Segment] = []
        func push(_ operation: Op, _ chunk: String) {
            if let last = out.last, last.op == operation {
                out[out.count - 1].text += chunk
            } else {
                out.append(Segment(op: operation, text: chunk))
            }
        }
        var row = 0, column = 0
        while row < oldCount && column < newCount {
            if old[row] == new[column] {
                push(.same, old[row])
                row += 1
                column += 1
            } else if lcs[row + 1][column] >= lcs[row][column + 1] {
                push(.removed, old[row])
                row += 1
            } else {
                push(.inserted, new[column])
                column += 1
            }
        }
        while row < oldCount { push(.removed, old[row]); row += 1 }
        while column < newCount { push(.inserted, new[column]); column += 1 }
        return out
    }

    /// How many separate swaps a diff holds: a run of changed words counts once.
    public static func changeCount(original: String, revised: String) -> Int {
        var runs = 0
        var inChange = false
        for segment in diff(original, revised) {
            let changed = segment.op != .same
            if changed && !inChange { runs += 1 }
            inChange = changed
        }
        return runs
    }
}
