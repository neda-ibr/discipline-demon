import Foundation
import Testing
@testable import DisciplineCore

private let cal = PlannerCalendar.make(timeZone: TimeZone(identifier: "Europe/Istanbul")!)
private let today = DayKey(year: 2026, month: 12, day: 2)
private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

@Test func returnsUndoneFromYesterday() {
    let t = TaskSnapshot(id: UUID(), scheduledStart: at(1, 23, 45), isDone: false)
    #expect(CarryOver.tasksToReturn([t], today: today, calendar: cal) == [t.id])
}

@Test func keepsDoneTasks() {
    let t = TaskSnapshot(id: UUID(), scheduledStart: at(1, 9), isDone: true)
    #expect(CarryOver.tasksToReturn([t], today: today, calendar: cal).isEmpty)
}

@Test func keepsTodayAndFuture() {
    let a = TaskSnapshot(id: UUID(), scheduledStart: at(2, 0), isDone: false)
    let b = TaskSnapshot(id: UUID(), scheduledStart: at(5, 10), isDone: false)
    #expect(CarryOver.tasksToReturn([a, b], today: today, calendar: cal).isEmpty)
}

@Test func ignoresInboxTasks() {
    let t = TaskSnapshot(id: UUID(), scheduledStart: nil, isDone: false)
    #expect(CarryOver.tasksToReturn([t], today: today, calendar: cal).isEmpty)
}

@Test func carryOverIsIdempotent() {
    var tasks = [TaskSnapshot(id: UUID(), scheduledStart: at(1, 9), isDone: false)]
    let first = CarryOver.tasksToReturn(tasks, today: today, calendar: cal)
    #expect(first.count == 1)
    tasks = tasks.map { first.contains($0.id) ? TaskSnapshot(id: $0.id, scheduledStart: nil, isDone: $0.isDone) : $0 }
    #expect(CarryOver.tasksToReturn(tasks, today: today, calendar: cal).isEmpty)
}
