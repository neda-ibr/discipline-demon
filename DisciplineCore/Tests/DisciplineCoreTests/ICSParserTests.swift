import Foundation
import Testing
@testable import DisciplineCore

func fixture(_ name: String) throws -> String {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: "ics", subdirectory: "Fixtures"))
    return try String(contentsOf: url, encoding: .utf8)
}

@Test func parsesBasicUTC() throws {
    let events = try ICSParser.parse(fixture("basic"))
    let e = try #require(events.first { $0.uid == "basic-1" })
    #expect(e.summary == "Standup")
    #expect(e.location == "Room 1")
    #expect(e.start == .utc(Date(timeIntervalSince1970: 1_796_115_600)))
    #expect(e.end == .utc(Date(timeIntervalSince1970: 1_796_119_200)))
    #expect(!e.isAllDay)
}

@Test func untitledAndDuration() throws {
    let e = try #require(try ICSParser.parse(fixture("basic")).first { $0.uid == "untitled-1" })
    #expect(e.summary == "(No title)")
    #expect(e.duration == 5400)
    #expect(e.end == nil)
}

@Test func parsesAllDay() throws {
    let e = try #require(try ICSParser.parse(fixture("allday")).first)
    #expect(e.isAllDay)
    #expect(e.start == .allDay(DayKey(year: 2026, month: 12, day: 1)))
    #expect(e.end == .allDay(DayKey(year: 2026, month: 12, day: 2)))
}

@Test func parsesTZID() throws {
    let e = try #require(try ICSParser.parse(fixture("tzid")).first)
    #expect(e.start == .zoned(DateComponents(year: 2026, month: 12, day: 1, hour: 9, minute: 0, second: 0), TimeZone(identifier: "America/New_York")!))
    #expect(e.start.resolve(in: TimeZone(identifier: "UTC")!) == Date(timeIntervalSince1970: 1_796_133_600))
}

@Test func unfoldsAndUnescapes() throws {
    let e = try #require(try ICSParser.parse(fixture("folded")).first)
    #expect(e.summary == "Lunch, with Sam; then gym\nbring towel")
}

@Test func collectsRRuleAndExdates() throws {
    let e = try #require(try ICSParser.parse(fixture("recurring")).first)
    #expect(e.rrule == "FREQ=WEEKLY;BYDAY=MO,WE;COUNT=6")
    #expect(e.exdates.count == 3)
}

@Test func parsesRecurrenceID() throws {
    let events = try ICSParser.parse(fixture("overrides"))
    #expect(events.count == 2)
    let o = try #require(events.first { $0.recurrenceID != nil })
    #expect(o.recurrenceID == .zoned(DateComponents(year: 2026, month: 12, day: 2, hour: 9, minute: 0, second: 0), TimeZone(identifier: "America/New_York")!))
}

@Test func skipsCancelled() throws {
    #expect(try ICSParser.parse(fixture("basic")).allSatisfy { $0.uid != "cancelled-1" })
}

@Test func rejectsNonCalendarText() {
    #expect(throws: ICSParseError.notACalendar) {
        try ICSParser.parse("<!DOCTYPE html><html><body>Sign in</body></html>")
    }
}
