import Foundation
import Testing
@testable import DisciplineCore

private let utc = TimeZone(identifier: "UTC")!
private let ny = TimeZone(identifier: "America/New_York")!
private let wide = DateInterval(start: Date(timeIntervalSince1970: 1_780_000_000), duration: 86_400 * 400)

private func event(start: ICSDate, end: ICSDate? = nil, rrule: String?, uid: String = "e1") -> ICSEvent {
    var allDay = false
    if case .allDay = start { allDay = true }
    return ICSEvent(uid: uid, summary: "E", location: nil, start: start, end: end, duration: nil,
                    rrule: rrule, exdates: [], recurrenceID: nil, isAllDay: allDay)
}
private func nyComps(_ y: Int, _ m: Int, _ d: Int, _ h: Int) -> DateComponents {
    DateComponents(year: y, month: m, day: d, hour: h, minute: 0, second: 0)
}
private func days(_ xs: [EventInstance], _ tz: TimeZone) -> [Int] {
    let cal = PlannerCalendar.make(timeZone: tz)
    return xs.map { cal.component(.day, from: $0.start) }
}

@Test func dailyWithCount() {
    let e = event(start: .utc(Date(timeIntervalSince1970: 1_796_115_600)), rrule: "FREQ=DAILY;COUNT=3")
    let out = ICSRecurrence.expand([e], in: wide, viewerTimeZone: utc)
    #expect(days(out, utc) == [1, 2, 3])
}

@Test func weeklyByDay() throws {
    var e = try #require(try ICSParser.parse(fixture("recurring")).first)
    e.exdates = []
    let out = ICSRecurrence.expand([e], in: wide, viewerTimeZone: ny)
    #expect(days(out, ny) == [30, 2, 7, 9, 14, 16])
}

@Test func exdateRemovesInstance() throws {
    let e = try #require(try ICSParser.parse(fixture("recurring")).first)
    let out = ICSRecurrence.expand([e], in: wide, viewerTimeZone: ny)
    #expect(days(out, ny) == [30, 2, 16])
}

@Test func monthlyNthWeekday() {
    let e = event(start: .zoned(nyComps(2026, 12, 8, 18), ny), rrule: "FREQ=MONTHLY;BYDAY=2TU;COUNT=3")
    let out = ICSRecurrence.expand([e], in: wide, viewerTimeZone: ny)
    let cal = PlannerCalendar.make(timeZone: ny)
    #expect(out.map { cal.dateComponents([.month, .day], from: $0.start) } == [
        DateComponents(month: 12, day: 8), DateComponents(month: 1, day: 12), DateComponents(month: 2, day: 9),
    ])
}

@Test func monthlyLastFriday() {
    let e = event(start: .zoned(nyComps(2026, 12, 25, 10), ny), rrule: "FREQ=MONTHLY;BYDAY=-1FR;COUNT=2")
    #expect(days(ICSRecurrence.expand([e], in: wide, viewerTimeZone: ny), ny) == [25, 29])
}

@Test func untilIsInclusive() {
    let e = event(start: .utc(Date(timeIntervalSince1970: 1_796_115_600)), rrule: "FREQ=DAILY;UNTIL=20261203T090000Z")
    #expect(days(ICSRecurrence.expand([e], in: wide, viewerTimeZone: utc), utc) == [1, 2, 3])
}

@Test func overrideReplacesInstance() throws {
    let events = try ICSParser.parse(fixture("overrides"))
    let out = ICSRecurrence.expand(events, in: wide, viewerTimeZone: ny)
    #expect(out.count == 3)
    let cal = PlannerCalendar.make(timeZone: ny)
    let moved = try #require(out.first { cal.component(.day, from: $0.start) == 2 })
    #expect(moved.title == "Daily sync (moved)")
    #expect(cal.component(.hour, from: moved.start) == 14)
}

@Test func weeklyAcrossDSTKeepsWallClock() {
    let e = event(start: .zoned(nyComps(2026, 10, 26, 9), ny), end: .zoned(nyComps(2026, 10, 26, 10), ny),
                  rrule: "FREQ=WEEKLY;UNTIL=20261109T235959Z")
    let out = ICSRecurrence.expand([e], in: wide, viewerTimeZone: ny)
    let cal = PlannerCalendar.make(timeZone: ny)
    #expect(out.count == 3)
    #expect(out.allSatisfy { cal.component(.hour, from: $0.start) == 9 && $0.end.timeIntervalSince($0.start) == 3600 })
}

@Test func allDayEventStaysOnDate() {
    let e = event(start: .allDay(DayKey(year: 2026, month: 12, day: 1)), end: .allDay(DayKey(year: 2026, month: 12, day: 2)), rrule: nil)
    for id in ["Pacific/Auckland", "America/Los_Angeles"] {
        let tz = TimeZone(identifier: id)!
        let out = ICSRecurrence.expand([e], in: wide, viewerTimeZone: tz)
        #expect(out.count == 1)
        #expect(out[0].isAllDay)
        #expect(out[0].start == DayKey(year: 2026, month: 12, day: 1).startDate(in: PlannerCalendar.make(timeZone: tz)))
    }
}

@Test func unsupportedRuleFallsBack() {
    let e = event(start: .utc(Date(timeIntervalSince1970: 1_796_115_600)), rrule: "FREQ=WEEKLY;BYSETPOS=1")
    #expect(ICSRecurrence.expand([e], in: wide, viewerTimeZone: utc).count == 1)
}

@Test func onlyInstancesInRange() {
    let e = event(start: .utc(Date(timeIntervalSince1970: 1_796_115_600)), rrule: "FREQ=DAILY")
    let range = DateInterval(start: Date(timeIntervalSince1970: 1_796_115_600 + 86_400 * 10), duration: 86_400 * 3)
    #expect(ICSRecurrence.expand([e], in: range, viewerTimeZone: utc).count == 3)
}

@Test func oldDailyRuleStillReachesRange() {
    // Daily since 2015 — more than 2,000 occurrences before the visible week.
    let e = event(start: .utc(Date(timeIntervalSince1970: 1_420_102_800)), rrule: "FREQ=DAILY")
    let range = DateInterval(start: Date(timeIntervalSince1970: 1_796_083_200), duration: 86_400 * 7)
    #expect(ICSRecurrence.expand([e], in: range, viewerTimeZone: utc).count == 7)
}

@Test func cancelledOverrideHidesInstance() throws {
    let text = """
    BEGIN:VCALENDAR
    BEGIN:VEVENT
    UID:c1
    DTSTART:20261201T090000Z
    DTEND:20261201T100000Z
    RRULE:FREQ=DAILY;COUNT=3
    SUMMARY:Sync
    END:VEVENT
    BEGIN:VEVENT
    UID:c1
    RECURRENCE-ID:20261202T090000Z
    DTSTART:20261202T090000Z
    DTEND:20261202T100000Z
    STATUS:CANCELLED
    SUMMARY:Sync
    END:VEVENT
    END:VCALENDAR
    """
    let out = ICSRecurrence.expand(try ICSParser.parse(text), in: wide, viewerTimeZone: utc)
    #expect(days(out, utc) == [1, 3])
}
