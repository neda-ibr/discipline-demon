import Foundation

public enum RoutineKind: String, Codable, Sendable, CaseIterable {
    /// Same time every day (wake up, skincare).
    case fixedDaily
    /// Every day, time varies (lunch, dinner).
    case flexibleDaily
    /// Once a week, time varies (laundry).
    case weekly
}

public struct RoutineSpec: Sendable {
    public let id: UUID
    public var kind: RoutineKind
    public var defaultMinuteOfDay: Int?
    public var durationMinutes: Int
    public var isActive: Bool

    public init(id: UUID, kind: RoutineKind, defaultMinuteOfDay: Int?, durationMinutes: Int, isActive: Bool) {
        self.id = id
        self.kind = kind
        self.defaultMinuteOfDay = defaultMinuteOfDay
        self.durationMinutes = durationMinutes
        self.isActive = isActive
    }
}

public struct OccurrenceRecord: Sendable {
    public let routineID: UUID
    /// The day for daily kinds, the week's Monday for weekly.
    public let periodKey: DayKey
    /// The day it was placed on.
    public let scheduledDay: DayKey?
    public let startMinuteOfDay: Int?
    public let isDone: Bool
    public let isSkipped: Bool

    public init(routineID: UUID, periodKey: DayKey, scheduledDay: DayKey?, startMinuteOfDay: Int?, isDone: Bool, isSkipped: Bool) {
        self.routineID = routineID
        self.periodKey = periodKey
        self.scheduledDay = scheduledDay
        self.startMinuteOfDay = startMinuteOfDay
        self.isDone = isDone
        self.isSkipped = isSkipped
    }
}

public struct NewOccurrence: Equatable, Sendable {
    public let routineID: UUID
    public let periodKey: DayKey
    public let scheduledDay: DayKey?
    public let startMinuteOfDay: Int?

    public init(routineID: UUID, periodKey: DayKey, scheduledDay: DayKey?, startMinuteOfDay: Int?) {
        self.routineID = routineID
        self.periodKey = periodKey
        self.scheduledDay = scheduledDay
        self.startMinuteOfDay = startMinuteOfDay
    }
}

public enum RoutinePlanner {
    public static func periodKey(for kind: RoutineKind, day: DayKey, calendar: Calendar) -> DayKey {
        kind == .weekly ? weekStart(of: day, calendar: calendar) : day
    }

    /// Occurrences that should exist for `day` but don't yet.
    public static func occurrencesToCreate(day: DayKey, routines: [RoutineSpec], existing: [OccurrenceRecord], calendar: Calendar) -> [NewOccurrence] {
        routines.compactMap { r in
            guard r.isActive else { return nil }
            let key = periodKey(for: r.kind, day: day, calendar: calendar)
            if existing.contains(where: { $0.routineID == r.id && $0.periodKey == key }) { return nil }
            if r.kind == .fixedDaily {
                return NewOccurrence(routineID: r.id, periodKey: key, scheduledDay: day, startMinuteOfDay: r.defaultMinuteOfDay)
            }
            return NewOccurrence(routineID: r.id, periodKey: key, scheduledDay: nil, startMinuteOfDay: nil)
        }
    }

    /// Routines that still need placing on `day`, in input order.
    public static func trayRoutineIDs(day: DayKey, routines: [RoutineSpec], occurrences: [OccurrenceRecord], calendar: Calendar) -> [UUID] {
        routines.compactMap { r in
            guard r.isActive, r.kind != .fixedDaily else { return nil }
            let key = periodKey(for: r.kind, day: day, calendar: calendar)
            guard let o = occurrences.first(where: { $0.routineID == r.id && $0.periodKey == key }) else { return r.id }
            if o.isDone || o.isSkipped { return nil }
            if o.startMinuteOfDay == nil { return r.id }
            if r.kind == .weekly, let placed = o.scheduledDay, placed < day { return r.id }
            return nil
        }
    }
}
