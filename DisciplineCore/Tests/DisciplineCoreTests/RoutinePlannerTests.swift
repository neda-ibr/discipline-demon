import Foundation
import Testing
@testable import DisciplineCore

private let cal = PlannerCalendar.make(timeZone: TimeZone(identifier: "UTC")!)
private func d(_ y: Int, _ m: Int, _ day: Int) -> DayKey { DayKey(year: y, month: m, day: day) }

private let wake = RoutineSpec(id: UUID(), kind: .fixedDaily, defaultMinuteOfDay: 420, durationMinutes: 15, isActive: true)
private let lunch = RoutineSpec(id: UUID(), kind: .flexibleDaily, defaultMinuteOfDay: nil, durationMinutes: 45, isActive: true)
private let laundry = RoutineSpec(id: UUID(), kind: .weekly, defaultMinuteOfDay: nil, durationMinutes: 90, isActive: true)

@Test func fixedGetsDefaultTime() {
    let out = RoutinePlanner.occurrencesToCreate(day: d(2026, 12, 2), routines: [wake], existing: [], calendar: cal)
    #expect(out == [NewOccurrence(routineID: wake.id, periodKey: d(2026, 12, 2), scheduledDay: d(2026, 12, 2), startMinuteOfDay: 420)])
}

@Test func flexibleHasNoStart() {
    let out = RoutinePlanner.occurrencesToCreate(day: d(2026, 12, 2), routines: [lunch], existing: [], calendar: cal)
    #expect(out == [NewOccurrence(routineID: lunch.id, periodKey: d(2026, 12, 2), scheduledDay: nil, startMinuteOfDay: nil)])
}

@Test func weeklyKeyedByMonday() {
    let out = RoutinePlanner.occurrencesToCreate(day: d(2026, 12, 2), routines: [laundry], existing: [], calendar: cal)
    #expect(out.map(\.periodKey) == [d(2026, 11, 30)])
}

@Test func noDuplicatesWhenExisting() {
    let existing = [
        OccurrenceRecord(routineID: wake.id, periodKey: d(2026, 12, 2), scheduledDay: d(2026, 12, 2), startMinuteOfDay: 420, isDone: false, isSkipped: false),
        OccurrenceRecord(routineID: laundry.id, periodKey: d(2026, 11, 30), scheduledDay: nil, startMinuteOfDay: nil, isDone: false, isSkipped: false),
    ]
    let out = RoutinePlanner.occurrencesToCreate(day: d(2026, 12, 2), routines: [wake, laundry], existing: existing, calendar: cal)
    #expect(out.isEmpty)
}

@Test func inactiveCreatesNothing() {
    var off = wake
    off.isActive = false
    #expect(RoutinePlanner.occurrencesToCreate(day: d(2026, 12, 2), routines: [off], existing: [], calendar: cal).isEmpty)
}

@Test func weeklyHiddenAfterDone() {
    let done = OccurrenceRecord(routineID: laundry.id, periodKey: d(2026, 11, 30), scheduledDay: d(2026, 12, 1), startMinuteOfDay: 1080, isDone: true, isSkipped: false)
    for day in 2...6 {
        #expect(RoutinePlanner.trayRoutineIDs(day: d(2026, 12, day), routines: [laundry], occurrences: [done], calendar: cal).isEmpty)
    }
    // Next Monday: the new week's occurrence doesn't exist yet → still in tray once created; with no record the routine is in the tray.
    #expect(RoutinePlanner.trayRoutineIDs(day: d(2026, 12, 7), routines: [laundry], occurrences: [done], calendar: cal) == [laundry.id])
}

@Test func weeklyMissedReturnsToTray() {
    let missed = OccurrenceRecord(routineID: laundry.id, periodKey: d(2026, 11, 30), scheduledDay: d(2026, 12, 1), startMinuteOfDay: 1080, isDone: false, isSkipped: false)
    #expect(RoutinePlanner.trayRoutineIDs(day: d(2026, 12, 1), routines: [laundry], occurrences: [missed], calendar: cal).isEmpty)
    #expect(RoutinePlanner.trayRoutineIDs(day: d(2026, 12, 2), routines: [laundry], occurrences: [missed], calendar: cal) == [laundry.id])
}

@Test func skippedNotInTray() {
    let skipped = OccurrenceRecord(routineID: lunch.id, periodKey: d(2026, 12, 2), scheduledDay: nil, startMinuteOfDay: nil, isDone: false, isSkipped: true)
    #expect(RoutinePlanner.trayRoutineIDs(day: d(2026, 12, 2), routines: [lunch], occurrences: [skipped], calendar: cal).isEmpty)
}

@Test func fixedNeverInTray() {
    #expect(RoutinePlanner.trayRoutineIDs(day: d(2026, 12, 2), routines: [wake], occurrences: [], calendar: cal).isEmpty)
}
