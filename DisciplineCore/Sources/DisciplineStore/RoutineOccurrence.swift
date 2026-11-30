import Foundation
import SwiftData
import DisciplineCore

/// One day's (or, for weekly routines, one week's) instance of a routine.
@Model
public final class RoutineOccurrence {
    public var id: UUID = UUID()
    public var routine: Routine?
    /// "yyyy-MM-dd": the day for daily routines, the week's Monday for weekly ones.
    public var periodKey: String = ""
    /// "yyyy-MM-dd" of the day it is placed on.
    public var scheduledDay: String?
    public var startMinuteOfDay: Int?
    public var durationMinutes: Int = 30
    public var isDone: Bool = false
    public var isSkipped: Bool = false

    public init(routine: Routine, periodKey: DayKey, scheduledDay: DayKey?, startMinuteOfDay: Int?, durationMinutes: Int) {
        self.routine = routine
        self.periodKey = periodKey.description
        self.scheduledDay = scheduledDay?.description
        self.startMinuteOfDay = startMinuteOfDay
        self.durationMinutes = durationMinutes
    }

    public var record: OccurrenceRecord? {
        guard let routine, let period = DayKey(string: periodKey) else { return nil }
        return OccurrenceRecord(routineID: routine.id, periodKey: period, scheduledDay: scheduledDay.flatMap(DayKey.init(string:)),
                                startMinuteOfDay: startMinuteOfDay, isDone: isDone, isSkipped: isSkipped)
    }
}
