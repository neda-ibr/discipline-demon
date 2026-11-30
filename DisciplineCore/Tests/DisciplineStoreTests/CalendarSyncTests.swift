import Foundation
import SwiftData
import Testing
import DisciplineCore
@testable import DisciplineStore

private let ics = """
BEGIN:VCALENDAR
BEGIN:VEVENT
UID:a
DTSTART:20261202T100000Z
DTEND:20261202T110000Z
SUMMARY:Lecture
END:VEVENT
END:VCALENDAR
"""

final class FakeLoader: @unchecked Sendable {
    var responses: [(Int, String)]
    var requested: [URL] = []
    var duringLoad: (@MainActor () -> Void)?
    init(_ responses: [(Int, String)]) { self.responses = responses }
    func load(_ url: URL) async throws -> (Data, URLResponse) {
        requested.append(url)
        if let hook = duringLoad { await hook() }
        let (status, body) = responses.removeFirst()
        return (Data(body.utf8), HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }
}

@MainActor @Suite struct CalendarSyncTests {
    let context: ModelContext
    let cal = PlannerCalendar.make(timeZone: TimeZone(identifier: "UTC")!)

    init() throws {
        let container = try ModelContainer(for: PlannerStore.schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        context = ModelContext(container)
    }

    private func source(_ url: String = "https://calendar.google.com/calendar/ical/x/basic.ics") -> CalendarSource {
        let s = CalendarSource(name: "School", icsURL: url, colorHex: "#FF0000")
        context.insert(s)
        return s
    }

    @Test func successStoresRawAndClearsError() async {
        let loader = FakeLoader([(200, ics)])
        let sync = CalendarSync(context: context, calendar: cal, load: loader.load)
        let s = source()
        s.lastError = "old"
        await sync.refresh(s)
        #expect(s.rawICS == ics)
        #expect(s.lastError == nil)
        #expect(s.lastFetchedAt != nil)
        #expect(sync.instances(on: DayKey(year: 2026, month: 12, day: 2)).map(\.0.title) == ["Lecture"])
    }

    @Test func failedFetchKeepsCache() async {
        let loader = FakeLoader([(200, ics), (200, "<html>Sign in</html>"), (404, "")])
        let sync = CalendarSync(context: context, calendar: cal, load: loader.load)
        let s = source()
        await sync.refresh(s)
        await sync.refresh(s)
        #expect(s.rawICS == ics)
        #expect(s.lastError == "That link isn't a calendar. Use the \u{201C}Secret address in iCal format\u{201D}.")
        await sync.refresh(s)
        #expect(s.rawICS == ics)
        #expect(s.lastError == "Couldn't reach this calendar.")
        #expect(sync.instances(on: DayKey(year: 2026, month: 12, day: 2)).count == 1)
    }

    @Test func webcalRewritten() async {
        let loader = FakeLoader([(200, ics)])
        let sync = CalendarSync(context: context, calendar: cal, load: loader.load)
        await sync.refresh(source("webcal://example.com/cal.ics"))
        #expect(loader.requested.map(\.absoluteString) == ["https://example.com/cal.ics"])
    }

    @Test func disabledSourceHasNoInstances() async {
        let loader = FakeLoader([(200, ics)])
        let sync = CalendarSync(context: context, calendar: cal, load: loader.load)
        let s = source()
        await sync.refresh(s)
        s.isEnabled = false
        #expect(sync.instances(on: DayKey(year: 2026, month: 12, day: 2)).isEmpty)
    }

    @Test func invalidURLRecordsError() async {
        let sync = CalendarSync(context: context, calendar: cal, load: FakeLoader([]).load)
        let s = source("not a url")
        await sync.refresh(s)
        #expect(s.lastError == "That doesn't look like a web address.")
    }
    @Test func removingDuringRefreshDoesNotResurrect() async {
        let loader = FakeLoader([(200, ics)])
        let sync = CalendarSync(context: context, calendar: cal, load: loader.load)
        let s = source()
        loader.duringLoad = { sync.remove(s) }
        await sync.refresh(s)
        #expect(sync.sources().isEmpty)
        #expect(sync.instances(on: DayKey(year: 2026, month: 12, day: 2)).isEmpty)
    }

    @Test func expandsOncePerWeekAndKeepsCacheWhenUnchanged() async {
        let loader = FakeLoader([(200, ics), (200, ics)])
        let sync = CalendarSync(context: context, calendar: cal, load: loader.load)
        let s = source()
        await sync.refresh(s)
        _ = sync.instances(on: DayKey(year: 2026, month: 12, day: 2))
        _ = sync.instances(on: DayKey(year: 2026, month: 12, day: 3))
        #expect(sync.expansionCount == 1)
        await sync.refresh(s)
        _ = sync.instances(on: DayKey(year: 2026, month: 12, day: 2))
        #expect(sync.expansionCount == 1)
    }
}
