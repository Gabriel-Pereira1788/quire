import Foundation

/// Cross-cutting text utilities shared by modules and Infra/AI (demo fallback copy).
public enum TextMetrics {
    public static func wordCount(_ text: String) -> Int {
        text.split { $0.isWhitespace || $0.isNewline }.filter { $0.contains(where: \.isLetter) || $0.contains(where: \.isNumber) }.count
    }

    public static func characterCount(_ text: String) -> Int {
        text.count
    }
}
