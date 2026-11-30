import Foundation
import Testing
@testable import DisciplineCore

@Test func weekStartIsMonday() {
    let cal = PlannerCalendar.make(timeZone: TimeZone(identifier: "UTC")!)
    let sunday = DayKey(year: 2026, month: 12, day: 6)
    #expect(weekStart(of: sunday, calendar: cal) == DayKey(year: 2026, month: 11, day: 30))
    #expect(weekStart(of: DayKey(year: 2026, month: 11, day: 30), calendar: cal) == DayKey(year: 2026, month: 11, day: 30))
}

@Test func dayKeyRoundTripsLocalMidnight() {
    let cal = PlannerCalendar.make(timeZone: TimeZone(identifier: "America/Los_Angeles")!)
    let key = DayKey(year: 2026, month: 3, day: 8) // DST day
    #expect(DayKey(key.startDate(in: cal), calendar: cal) == key)
    #expect(key.adding(days: 1, calendar: cal) == DayKey(year: 2026, month: 3, day: 9))
}
