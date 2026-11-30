import Foundation
import SwiftData
import DisciplineCore

@Model
public final class Routine {
    public var id: UUID = UUID()
    public var title: String = ""
    public var kindRaw: String = RoutineKind.fixedDaily.rawValue
    /// Minutes after midnight; only for fixed routines.
    public var defaultMinuteOfDay: Int?
    public var durationMinutes: Int = 30
    public var isActive: Bool = true
    public var sortOrder: Int = 0
    /// Deleted by the user: hidden everywhere, but past days still show it.
    public var isArchived: Bool = false
    @Relationship(deleteRule: .cascade, inverse: \RoutineOccurrence.routine)
    public var occurrences: [RoutineOccurrence] = []

    public var kind: RoutineKind {
        get { RoutineKind(rawValue: kindRaw) ?? .fixedDaily }
        set { kindRaw = newValue.rawValue }
    }

    public var spec: RoutineSpec {
        RoutineSpec(id: id, kind: kind, defaultMinuteOfDay: defaultMinuteOfDay, durationMinutes: durationMinutes, isActive: isActive)
    }

    public init(title: String, kind: RoutineKind, defaultMinuteOfDay: Int?, durationMinutes: Int, sortOrder: Int) {
        self.title = title
        self.kindRaw = kind.rawValue
        self.defaultMinuteOfDay = defaultMinuteOfDay
        self.durationMinutes = durationMinutes
        self.sortOrder = sortOrder
    }
}
