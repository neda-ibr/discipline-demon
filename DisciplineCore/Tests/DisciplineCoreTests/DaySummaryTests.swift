import Foundation
import Testing
@testable import DisciplineCore

private let cal = PlannerCalendar.make(timeZone: TimeZone(identifier: "Europe/Istanbul")!)
private let day = DayKey(year: 2026, month: 11, day: 30)
private func at(_ h: Int, _ m: Int = 0) -> Date {
    cal.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: h, minute: m))!
}

@Test func formatsExampleDay() {
    let items = [
        SummaryItem(title: "Lecture", start: at(10), end: at(11), isAllDay: false, kind: .event(calendarName: "School")),
        SummaryItem(title: "Skincare", start: at(7, 15), end: at(7, 30), isAllDay: false, kind: .checkable(isDone: false)),
        SummaryItem(title: "Wake up", start: at(7), end: at(7, 15), isAllDay: false, kind: .checkable(isDone: true)),
        SummaryItem(title: "Holiday", start: at(0), end: nil, isAllDay: true, kind: .event(calendarName: "Holidays")),
        SummaryItem(title: "Unplaced lunch", start: nil, end: nil, isAllDay: false, kind: .checkable(isDone: false)),
    ]
    #expect(DaySummary.plainText(day: day, items: items, calendar: cal) == """
    All day      Holiday (Holidays)
    07:00        [x] Wake up
    07:15        [ ] Skincare
    10:00–11:00  Lecture (School)

    1 of 2 done.

    Planned with Discipline Demon
    """)
}

@Test func subjectFormat() {
    #expect(DaySummary.subject(day: day, calendar: cal) == "My day — Monday, November 30")
}

@Test func emptyDay() {
    #expect(DaySummary.plainText(day: day, items: [], calendar: cal) == "Nothing planned.\n\nPlanned with Discipline Demon")
}

@Test func mailtoEncodesSubjectAndBody() {
    let url = DaySummary.mailtoURL(subject: "My day — Monday", body: "07:00  [x] Wake up\nDone & dusted")
    #expect(url.absoluteString == "mailto:?subject=My%20day%20%E2%80%94%20Monday&body=07%3A00%20%20%5Bx%5D%20Wake%20up%0ADone%20%26%20dusted")
}
