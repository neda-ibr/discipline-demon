import Foundation

public struct TaskSnapshot: Sendable {
    public let id: UUID
    public let scheduledStart: Date?
    public let isDone: Bool

    public init(id: UUID, scheduledStart: Date?, isDone: Bool) {
        self.id = id
        self.scheduledStart = scheduledStart
        self.isDone = isDone
    }
}

public enum CarryOver {
    /// Unfinished tasks scheduled on a day before `today`; they go back to the inbox.
    public static func tasksToReturn(_ tasks: [TaskSnapshot], today: DayKey, calendar: Calendar) -> [UUID] {
        tasks.compactMap { t in
            guard !t.isDone, let start = t.scheduledStart else { return nil }
            return DayKey(start, calendar: calendar) < today ? t.id : nil
        }
    }
}
