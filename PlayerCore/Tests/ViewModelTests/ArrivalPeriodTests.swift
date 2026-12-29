import Foundation
import Testing
@testable import ViewModels

@Suite("ArrivalPeriodTests")
struct ArrivalPeriodTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Sofia") ?? .gmt
        calendar.firstWeekday = 2
        return calendar
    }()

    /// A Thursday, half past one in the afternoon.
    private var now: Date {
        date(2026, 12, 24, 13, 30)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)) ?? .now
    }

    private func period(_ date: Date) -> ArrivalPeriod {
        ArrivalPeriod(addedAt: date.timeIntervalSince1970, now: now, calendar: calendar)
    }

    @Test("days count from midnight, not from 24 hours ago")
    func days() {
        #expect(period(date(2026, 12, 24, 0, 1)) == .today)
        #expect(period(date(2026, 12, 23, 23, 59)) == .yesterday)
        #expect(period(date(2026, 12, 22)) == .thisWeek)
        #expect(period(date(2026, 12, 21, 0, 1)) == .thisWeek)
        #expect(period(date(2026, 12, 20)) == .thisMonth)
        #expect(period(date(2026, 11, 30)) == .month(year: 2026, month: 11))
        #expect(period(date(2025, 12, 24)) == .month(year: 2025, month: 12))
    }

    @Test("a clock set wrong once does not hide an album")
    func oddDates() {
        #expect(period(date(2027, 1, 5)) == .today)
        #expect(ArrivalPeriod(addedAt: nil, now: now, calendar: calendar) == .unknown)
        #expect(ArrivalPeriod(addedAt: 0, now: now, calendar: calendar) == .unknown)
    }

    @Test("neighbours of one period share a heading and keep their order")
    func sections() {
        let days = [date(2026, 12, 24, 9), date(2026, 12, 24, 8), date(2026, 12, 22), date(2026, 10, 1)]
        let sections = ArrivalPeriod.sections(of: days, now: now, calendar: calendar) { $0.timeIntervalSince1970 }
        #expect(sections.map(\.period) == [.today, .thisWeek, .month(year: 2026, month: 10)])
        #expect(sections.map(\.items.count) == [2, 1, 1])
        #expect(sections.flatMap(\.items) == days)
    }
}
