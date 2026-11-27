// Library dates read like speech: minutes, hours, yesterday, weekday, then a short date.

import XCTest
@testable import QuireDomain

final class RelativeDateTextTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo") ?? .current
        return calendar
    }

    private let now = Date(timeIntervalSince1970: 1_795_000_000)

    private func text(secondsAgo: TimeInterval) -> String {
        RelativeDateText.string(for: now.addingTimeInterval(-secondsAgo), now: now, calendar: calendar)
    }

    func test_string_whenUnderAMinute_saysNow() {
        XCTAssertEqual(text(secondsAgo: 20), "agora")
    }

    func test_string_whenMinutesAgo_countsMinutes() {
        XCTAssertEqual(text(secondsAgo: 125), "há 2 min")
    }

    func test_string_whenHoursAgoOnTheSameDay_countsHours() {
        let sameDayNoon = calendar.date(bySettingHour: 15, minute: 0, second: 0, of: now) ?? now
        let reference = sameDayNoon.addingTimeInterval(3 * 3_600 + 30)

        XCTAssertEqual(RelativeDateText.string(for: sameDayNoon, now: reference, calendar: calendar), "há 3 h")
    }

    func test_string_whenYesterday_saysYesterday() {
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: now) ?? now
        let yesterday = calendar.date(byAdding: .day, value: -1, to: noon) ?? noon

        XCTAssertEqual(RelativeDateText.string(for: yesterday, now: noon, calendar: calendar), "ontem")
    }

    func test_string_whenLongAgo_usesShortDate() {
        let result = text(secondsAgo: 40 * 86_400)

        XCTAssertFalse(result.contains("há"))
        XCTAssertTrue(result.range(of: #"^\d{1,2}\s"#, options: .regularExpression) != nil, result)
    }
}
