import Foundation

/// How long ago something was added, in the steps a listener thinks in.
///
/// The Albums screen puts a heading over each: what came in today is what was just
/// imported, and further back the days no longer matter.
public enum ArrivalPeriod: Hashable, Sendable {
    case today
    case yesterday
    /// Since the first day of this week.
    case thisWeek
    /// Since the first of this month.
    case thisMonth
    /// Any month before this one.
    case month(year: Int, month: Int)
    case unknown

    /// - Parameter seconds: since 1970; `nil` or zero where the date was never noted.
    public init(addedAt seconds: Double?, now: Date = .now, calendar: Calendar = .current) {
        guard let seconds, seconds > 0 else {
            self = .unknown
            return
        }
        let date = Date(timeIntervalSince1970: seconds)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        if date >= calendar.startOfDay(for: now) {
            self = .today
        } else if calendar.isDate(date, inSameDayAs: yesterday) {
            self = .yesterday
        } else if calendar.isDate(date, equalTo: now, toGranularity: .weekOfYear) {
            self = .thisWeek
        } else if calendar.isDate(date, equalTo: now, toGranularity: .month) {
            self = .thisMonth
        } else {
            let parts = calendar.dateComponents([.year, .month], from: date)
            self = .month(year: parts.year ?? 0, month: parts.month ?? 1)
        }
    }

    /// Cuts a list that is sorted by when things were added into its periods, in order.
    ///
    /// Neighbours only: a list sorted some other way would open a period twice.
    public static func sections<Item>(
        of items: [Item],
        now: Date = .now,
        calendar: Calendar = .current,
        addedAt: (Item) -> Double?
    ) -> [(period: ArrivalPeriod, items: [Item])] {
        var sections: [(period: ArrivalPeriod, items: [Item])] = []
        for item in items {
            let period = ArrivalPeriod(addedAt: addedAt(item), now: now, calendar: calendar)
            if sections.last?.period == period {
                sections[sections.count - 1].items.append(item)
            } else {
                sections.append((period, [item]))
            }
        }
        return sections
    }
}
