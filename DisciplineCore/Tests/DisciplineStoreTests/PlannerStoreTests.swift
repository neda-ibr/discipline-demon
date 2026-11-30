import Foundation
import SwiftData
import Testing
import DisciplineCore
@testable import DisciplineStore

@MainActor
final class Clock {
    var now: Date
    init(_ now: Date) { self.now = now }
}

@MainActor
private func makeStore(_ clock: Clock) throws -> PlannerStore {
    let container = try ModelContainer(for: PlannerStore.schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
    return PlannerStore(context: ModelContext(container), now: { clock.now },
                        calendar: PlannerCalendar.make(timeZone: TimeZone(identifier: "UTC")!), defaults: defaults)
}

private let utcCal = PlannerCalendar.make(timeZone: TimeZone(identifier: "UTC")!)
private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    utcCal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}
private let dec1 = DayKey(year: 2026, month: 12, day: 1)
private let dec2 = DayKey(year: 2026, month: 12, day: 2)

/// The routines older versions added on first launch; the tests use them as sample data.
@MainActor
private func addSampleRoutines(_ store: PlannerStore) {
    for s in PlannerStore.oldStarterRoutines {
        store.addRoutine(title: s.title, kind: s.kind, defaultMinuteOfDay: s.minute, durationMinutes: s.duration)
    }
}

@MainActor @Suite struct PlannerStoreTests {
    @Test func addTaskTrimsAndRejectsEmpty() throws {
        let store = try makeStore(Clock(at(2, 9)))
        #expect(store.addTask("   ") == nil)
        #expect(store.addTask(" call mom ")?.title == "call mom")
        #expect(store.inboxTasks().map(\.title) == ["call mom"])
    }

    @Test func addScheduledTaskPlacesItOnTheDay() throws {
        let store = try makeStore(Clock(at(2, 9)))
        #expect(store.addScheduledTask("  ", start: at(2, 14), minutes: 45) == nil)
        let task = try #require(store.addScheduledTask(" Dentist ", start: at(2, 14), minutes: 45))
        #expect(task.title == "Dentist")
        #expect(task.durationMinutes == 45)
        #expect(store.inboxTasks().isEmpty)
        #expect(store.items(on: dec2).map(\.title) == ["Dentist"])
        #expect(store.addScheduledTask("Quick", start: at(2, 15), minutes: 5)?.durationMinutes == 15)
    }

    @Test func newStoreHasNoRoutines() throws {
        let store = try makeStore(Clock(at(2, 9)))
        store.removeUntouchedStarters()
        #expect(store.routines().isEmpty)
    }

    @Test func untouchedStartersAreRemovedOnce() throws {
        let store = try makeStore(Clock(at(2, 9)))
        addSampleRoutines(store)
        store.defaults.set(true, forKey: PlannerStore.didSeedKey)
        let breakfast = try #require(store.routines().first { $0.title == "Breakfast" })
        breakfast.durationMinutes = 20
        store.addRoutine(title: "Gym", kind: .weekly, defaultMinuteOfDay: nil, durationMinutes: 60)
        store.removeUntouchedStarters()
        #expect(store.routines().map(\.title) == ["Breakfast", "Gym"])
        addSampleRoutines(store)
        store.removeUntouchedStarters()
        #expect(store.routines().count == 10)
    }

    @Test func startersAreKeptIfTheyWereNeverSeeded() throws {
        let store = try makeStore(Clock(at(2, 9)))
        addSampleRoutines(store)
        store.removeUntouchedStarters()
        #expect(store.routines().count == 8)
    }

    @Test func removingStartersKeepsTickedHistory() throws {
        let clock = Clock(at(1, 9))
        let store = try makeStore(clock)
        addSampleRoutines(store)
        store.defaults.set(true, forKey: PlannerStore.didSeedKey)
        store.materialize(day: dec1)
        let wake = try #require(store.allOccurrences().first { $0.routine?.title == "Wake up" })
        store.toggleDone(wake)
        clock.now = at(2, 9)
        store.rolloverIfNeeded()
        store.removeUntouchedStarters()
        #expect(store.items(on: dec1).contains { $0.title == "Wake up" && $0.isDone == true })
        store.materialize(day: dec2)
        #expect(store.items(on: dec2).isEmpty)
    }

    @Test func materializeTwiceCreatesOnce() throws {
        let store = try makeStore(Clock(at(2, 9)))
        addSampleRoutines(store)
        store.materialize(day: dec2)
        store.materialize(day: dec2)
        #expect(store.allOccurrences().count == 8)
    }

    @Test func fixedRoutinesAppearOnTheDay() throws {
        let store = try makeStore(Clock(at(2, 9)))
        addSampleRoutines(store)
        store.materialize(day: dec2)
        let titles = store.items(on: dec2).map(\.title)
        #expect(titles == ["Wake up", "Skincare", "Breakfast", "Wind down", "Sleep"])
    }

    @Test func trayHasLunchDinnerLaundry() throws {
        let store = try makeStore(Clock(at(2, 9)))
        addSampleRoutines(store)
        store.materialize(day: dec2)
        #expect(store.trayOccurrences(day: dec2).map { $0.routine?.title } == ["Lunch", "Dinner", "Laundry"])
    }

    @Test func schedulingTrayItemMovesItToTheDay() throws {
        let store = try makeStore(Clock(at(2, 9)))
        addSampleRoutines(store)
        store.materialize(day: dec2)
        let lunch = try #require(store.trayOccurrences(day: dec2).first)
        store.scheduleOccurrence(lunch, day: dec2, minuteOfDay: 12 * 60 + 30)
        #expect(store.trayOccurrences(day: dec2).count == 2)
        #expect(store.items(on: dec2).contains { $0.title == "Lunch" && $0.start == at(2, 12, 30) })
    }

    @Test func dayRolloverRunsOnce() throws {
        let clock = Clock(at(1, 9))
        let store = try makeStore(clock)
        store.rolloverIfNeeded()
        let task = try #require(store.addTask("fix bike"))
        store.schedule(task, at: at(1, 15))
        clock.now = at(2, 8)
        store.rolloverIfNeeded()
        store.rolloverIfNeeded()
        #expect(task.scheduledStart == nil)
        #expect(task.carryOverCount == 1)
        #expect(store.inboxTasks().map(\.title) == ["fix bike"])
    }

    @Test func skipRemovesFromDayAndTray() throws {
        let store = try makeStore(Clock(at(2, 9)))
        addSampleRoutines(store)
        store.materialize(day: dec2)
        let skincare = try #require(store.allOccurrences().first { $0.routine?.title == "Skincare" })
        let lunch = try #require(store.trayOccurrences(day: dec2).first)
        store.skip(skincare)
        store.skip(lunch)
        #expect(!store.items(on: dec2).contains { $0.title == "Skincare" })
        #expect(store.trayOccurrences(day: dec2).map { $0.routine?.title } == ["Dinner", "Laundry"])
    }

    @Test func toggleDoneOnTask() throws {
        let store = try makeStore(Clock(at(2, 9)))
        let t = try #require(store.addTask("email prof"))
        store.schedule(t, at: at(2, 13))
        store.toggleDone(t)
        #expect(t.isDone && t.doneAt == at(2, 9))
        store.toggleDone(t)
        #expect(!t.isDone && t.doneAt == nil)
    }

    @Test func resizeHasMinimum() throws {
        let store = try makeStore(Clock(at(2, 9)))
        let t = try #require(store.addTask("x"))
        store.resize(t, minutes: 5)
        #expect(t.durationMinutes == 15)
    }
    @Test func flexibleCannotMoveToAnotherDay() throws {
        let store = try makeStore(Clock(at(2, 9)))
        addSampleRoutines(store)
        store.materialize(day: dec2)
        let lunch = try #require(store.trayOccurrences(day: dec2).first)
        #expect(!store.placeOccurrence(lunch, day: DayKey(year: 2026, month: 12, day: 3), minuteOfDay: 720))
        #expect(lunch.startMinuteOfDay == nil)
        #expect(store.placeOccurrence(lunch, day: dec2, minuteOfDay: 720))
    }

    @Test func weeklyCanMoveWithinItsWeekOnly() throws {
        let store = try makeStore(Clock(at(2, 9)))
        addSampleRoutines(store)
        store.materialize(day: dec2)
        let laundry = try #require(store.trayOccurrences(day: dec2).last)
        #expect(!store.placeOccurrence(laundry, day: DayKey(year: 2026, month: 12, day: 7), minuteOfDay: 1080))
        #expect(store.placeOccurrence(laundry, day: DayKey(year: 2026, month: 12, day: 3), minuteOfDay: 1080))
        #expect(laundry.scheduledDay == "2026-12-03")
    }
    @Test func editingFixedTimeUpdatesFutureNotToday() throws {
        let store = try makeStore(Clock(at(2, 9)))
        addSampleRoutines(store)
        let dec3 = DayKey(year: 2026, month: 12, day: 3)
        store.materialize(day: dec2)
        store.materialize(day: dec3)
        let breakfast = try #require(store.routines().first { $0.title == "Breakfast" })
        store.updateRoutine(breakfast, title: "Breakfast", kind: .fixedDaily, defaultMinuteOfDay: 480, durationMinutes: 30, isActive: true)
        let occs = store.allOccurrences().filter { $0.routine?.title == "Breakfast" }
        #expect(occs.first { $0.periodKey == "2026-12-02" }?.startMinuteOfDay == 450)
        #expect(occs.first { $0.periodKey == "2026-12-03" }?.startMinuteOfDay == 480)
    }

    @Test func deactivatingRemovesFutureOccurrences() throws {
        let store = try makeStore(Clock(at(2, 9)))
        addSampleRoutines(store)
        let dec3 = DayKey(year: 2026, month: 12, day: 3)
        store.materialize(day: dec2)
        store.materialize(day: dec3)
        let skincare = try #require(store.routines().first { $0.title == "Skincare" })
        store.updateRoutine(skincare, title: "Skincare", kind: .fixedDaily, defaultMinuteOfDay: 435, durationMinutes: 15, isActive: false)
        #expect(store.items(on: dec2).contains { $0.title == "Skincare" })
        #expect(!store.items(on: dec3).contains { $0.title == "Skincare" })
    }

    @Test func addAndDeleteRoutine() throws {
        let store = try makeStore(Clock(at(2, 9)))
        addSampleRoutines(store)
        let gym = store.addRoutine(title: " Gym ", kind: .weekly, defaultMinuteOfDay: nil, durationMinutes: 60)
        #expect(gym?.title == "Gym")
        #expect(store.routines().last?.title == "Gym")
        #expect(store.addRoutine(title: "  ", kind: .weekly, defaultMinuteOfDay: nil, durationMinutes: 60) == nil)
        store.deleteRoutine(try #require(gym))
        #expect(store.routines().count == 8)
    }

    @Test func nextUpSkipsDoneAndFinished() throws {
        let store = try makeStore(Clock(at(2, 7, 20)))
        addSampleRoutines(store)
        store.materialize(day: dec2)
        // Wake up 07:00–07:15 is over; Skincare 07:15–07:30 is in progress.
        #expect(store.nextUp()?.title == "Skincare")
        let skincare = try #require(store.allOccurrences().first { $0.routine?.title == "Skincare" })
        store.toggleDone(skincare)
        #expect(store.nextUp()?.title == "Breakfast")
        #expect(store.remainingToday().map(\.title) == ["Breakfast", "Wind down", "Sleep"])
    }

    @Test func summaryItemsForEmail() throws {
        let store = try makeStore(Clock(at(2, 9)))
        let t = try #require(store.addTask("email prof"))
        store.schedule(t, at: at(2, 13))
        store.toggleDone(t)
        let items = store.summaryItems(on: dec2)
        #expect(items.count == 1)
        #expect(items[0].title == "email prof" && items[0].start == at(2, 13))
        if case .checkable(let done) = items[0].kind { #expect(done) } else { Issue.record("expected checkable") }
    }
    @Test func todayFollowsRolloverNotRawClock() throws {
        let clock = Clock(at(1, 23, 50))
        let store = try makeStore(clock)
        store.rolloverIfNeeded()
        #expect(store.today == DayKey(year: 2026, month: 12, day: 1))
        clock.now = at(2, 0, 5)
        // Views read `today`; it changes in one observed step when the day rolls over.
        #expect(store.today == DayKey(year: 2026, month: 12, day: 1))
        store.rolloverIfNeeded()
        #expect(store.today == dec2)
    }

    @Test func deletingRoutineKeepsHistory() throws {
        let clock = Clock(at(1, 9))
        let store = try makeStore(clock)
        addSampleRoutines(store)
        store.rolloverIfNeeded()
        let wake = try #require(store.allOccurrences().first { $0.routine?.title == "Wake up" })
        store.toggleDone(wake)
        clock.now = at(2, 9)
        store.rolloverIfNeeded()
        store.materialize(day: DayKey(year: 2026, month: 12, day: 3))
        store.deleteRoutine(try #require(store.routines().first { $0.title == "Wake up" }))
        #expect(!store.routines().contains { $0.title == "Wake up" })
        #expect(store.items(on: dec1).contains { $0.title == "Wake up" && $0.isDone == true })
        #expect(!store.items(on: DayKey(year: 2026, month: 12, day: 3)).contains { $0.title == "Wake up" })
        store.materialize(day: DayKey(year: 2026, month: 12, day: 4))
        #expect(!store.items(on: DayKey(year: 2026, month: 12, day: 4)).contains { $0.title == "Wake up" })
    }
}
