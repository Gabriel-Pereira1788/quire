// Short, human dates for the library: "há 2 min", "ontem", "terça", "12 nov.".

import Foundation

public enum RelativeDateText {
    private static let locale = Locale(identifier: "pt_BR")

    public static func string(for date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return "agora" }
        if seconds < 3_600 { return "há \(Int(seconds / 60)) min" }
        if calendar.isDate(date, inSameDayAs: now) { return "há \(Int(seconds / 3_600)) h" }
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        if calendar.isDate(date, inSameDayAs: yesterday) { return "ontem" }
        if seconds < 7 * 86_400 { return format(date, "EEEE", calendar).components(separatedBy: "-").first ?? "" }
        return format(date, "d MMM", calendar)
    }

    private static func format(_ date: Date, _ pattern: String, _ calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.setLocalizedDateFormatFromTemplate(pattern)
        return formatter.string(from: date)
    }
}
