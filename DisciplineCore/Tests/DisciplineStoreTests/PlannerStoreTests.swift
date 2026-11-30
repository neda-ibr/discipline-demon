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
private let dec2 = DayKey(year: 2026, month: 12, day: 2)

@MainActor @Suite struct PlannerStoreTests {
    @Test func addTaskTrimsAndRejectsEmpty() throws {
        let store = try makeStore(Clock(at(2, 9)))
        #expect(store.addTask("   ") == nil)
        #expect(store.addTask(" call mom ")?.title == "call mom")
        #expect(store.inboxTasks().map(\.title) == ["call mom"])
    }

    @Test func seedCreatesEightRoutinesOnce() throws {
        let store = try makeStore(Clock(at(2, 9)))
        store.seedIfEmpty()
        store.seedIfEmpty()
        #expect(store.routines().count == 8)
        #expect(store.routines().first?.title == "Wake up")
    }

    @Test func materializeTwiceCreatesOnce() throws {
        let store = try makeStore(Clock(at(2, 9)))
        store.seedIfEmpty()
        store.materialize(day: dec2)
        store.materialize(day: dec2)
        #expect(store.allOccurrences().count == 8)
    }

    @Test func fixedRoutinesAppearOnTheDay() throws {
        let store = try makeStore(Clock(at(2, 9)))
        store.seedIfEmpty()
        store.materialize(day: dec2)
        let titles = store.items(on: dec2).map(\.title)
        #expect(titles == ["Wake up", "Skincare", "Breakfast", "Wind down", "Sleep"])
    }

    @Test func trayHasLunchDinnerLaundry() throws {
        let store = try makeStore(Clock(at(2, 9)))
        store.seedIfEmpty()
        store.materialize(day: dec2)
        #expect(store.trayOccurrences(day: dec2).map { $0.routine?.title } == ["Lunch", "Dinner", "Laundry"])
    }

    @Test func schedulingTrayItemMovesItToTheDay() throws {
        let store = try makeStore(Clock(at(2, 9)))
        store.seedIfEmpty()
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
        store.seedIfEmpty()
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
        store.seedIfEmpty()
        store.materialize(day: dec2)
        let lunch = try #require(store.trayOccurrences(day: dec2).first)
        #expect(!store.placeOccurrence(lunch, day: DayKey(year: 2026, month: 12, day: 3), minuteOfDay: 720))
        #expect(lunch.startMinuteOfDay == nil)
        #expect(store.placeOccurrence(lunch, day: dec2, minuteOfDay: 720))
    }

    @Test func weeklyCanMoveWithinItsWeekOnly() throws {
        let store = try makeStore(Clock(at(2, 9)))
        store.seedIfEmpty()
        store.materialize(day: dec2)
        let laundry = try #require(store.trayOccurrences(day: dec2).last)
        #expect(!store.placeOccurrence(laundry, day: DayKey(year: 2026, month: 12, day: 7), minuteOfDay: 1080))
        #expect(store.placeOccurrence(laundry, day: DayKey(year: 2026, month: 12, day: 3), minuteOfDay: 1080))
        #expect(laundry.scheduledDay == "2026-12-03")
    }
}
