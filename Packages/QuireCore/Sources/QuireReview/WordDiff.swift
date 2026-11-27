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

    public static func tokenize(_ s: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var currentIsSpace: Bool?
        for ch in s {
            let isSpace = ch.isWhitespace
            if let c = currentIsSpace, c != isSpace {
                tokens.append(current); current = ""
            }
            current.append(ch)
            currentIsSpace = isSpace
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    public static func diff(_ a: String, _ b: String) -> [Segment] {
        let x = tokenize(a), y = tokenize(b)
        let n = x.count, m = y.count
        // LCS table (passages are short — paragraphs — so O(n·m) is fine).
        var lcs = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)
        if n > 0 && m > 0 {
            for i in stride(from: n - 1, through: 0, by: -1) {
                for j in stride(from: m - 1, through: 0, by: -1) {
                    lcs[i][j] = x[i] == y[j] ? lcs[i + 1][j + 1] + 1 : max(lcs[i + 1][j], lcs[i][j + 1])
                }
            }
        }
        var out: [Segment] = []
        func push(_ op: Op, _ t: String) {
            if let last = out.last, last.op == op { out[out.count - 1].text += t } else { out.append(Segment(op: op, text: t)) }
        }
        var i = 0, j = 0
        while i < n && j < m {
            if x[i] == y[j] { push(.same, x[i]); i += 1; j += 1 }
            else if lcs[i + 1][j] >= lcs[i][j + 1] { push(.removed, x[i]); i += 1 }
            else { push(.inserted, y[j]); j += 1 }
        }
        while i < n { push(.removed, x[i]); i += 1 }
        while j < m { push(.inserted, y[j]); j += 1 }
        return out
    }
}
