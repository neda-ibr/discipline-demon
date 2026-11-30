import Foundation

/// The calendar the whole app uses: Gregorian, weeks start on Monday.
public enum PlannerCalendar {
    public static func make(timeZone: TimeZone = .current) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        cal.firstWeekday = 2
        cal.minimumDaysInFirstWeek = 4
        return cal
    }
}

/// A calendar day with no time, independent of time zone.
public struct DayKey: Hashable, Codable, Comparable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(_ date: Date, calendar: Calendar) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    /// Parses "yyyy-MM-dd".
    public init?(string: String) {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    /// "yyyy-MM-dd"
    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public func startDate(in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    public func adding(days: Int, calendar: Calendar) -> DayKey {
        DayKey(calendar.date(byAdding: .day, value: days, to: startDate(in: calendar))!, calendar: calendar)
    }

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

/// The Monday on or before `day`.
public func weekStart(of day: DayKey, calendar: Calendar) -> DayKey {
    let date = day.startDate(in: calendar)
    let weekday = calendar.component(.weekday, from: date) // 1 = Sunday
    let back = (weekday + 5) % 7
    return day.adding(days: -back, calendar: calendar)
}
