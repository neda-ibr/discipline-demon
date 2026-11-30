import Foundation
import Observation
import SwiftData
import DisciplineCore

/// Something drawn on the calendar.
public enum DayEntry: Identifiable {
    case task(TaskItem)
    case routine(RoutineOccurrence, start: Date)
    case event(EventInstance, CalendarSource)

    public var id: String {
        switch self {
        case .task(let t): "task-\(t.id)"
        case .routine(let o, _): "occ-\(o.id)"
        case .event(let e, let s): "evt-\(s.id)-\(e.uid)-\(e.start.timeIntervalSince1970)"
        }
    }

    public var title: String {
        switch self {
        case .task(let t): t.title
        case .routine(let o, _): o.routine?.title ?? ""
        case .event(let e, _): e.title
        }
    }

    public var start: Date {
        switch self {
        case .task(let t): t.scheduledStart ?? .distantPast
        case .routine(_, let start): start
        case .event(let e, _): e.start
        }
    }

    public var durationMinutes: Int {
        switch self {
        case .task(let t): t.durationMinutes
        case .routine(let o, _): o.durationMinutes
        case .event(let e, _): max(15, Int(e.end.timeIntervalSince(e.start) / 60))
        }
    }

    public var isDone: Bool? {
        switch self {
        case .task(let t): t.isDone
        case .routine(let o, _): o.isDone
        case .event: nil
        }
    }

    public var isAllDay: Bool {
        if case .event(let e, _) = self { return e.isAllDay }
        return false
    }
}

/// Every change the UI makes goes through here, and is saved right away.
@MainActor @Observable
public final class PlannerStore {
    public static let schema = Schema([TaskItem.self, Routine.self, RoutineOccurrence.self, CalendarSource.self])
    public static let lastRolloverKey = "lastRolloverDay"
    /// Set by 1.0.x, which added starter routines on first launch.
    public static let didSeedKey = "didSeedRoutines"
    public static let removedStartersKey = "removedStarterRoutines"

    public let context: ModelContext
    public let calendar: Calendar
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored let defaults: UserDefaults
    /// Supplies calendar events for a day; set by CalendarSync.
    @ObservationIgnored public var eventProvider: ((DayKey) -> [(EventInstance, CalendarSource)])?
    /// Bumped on every change so views re-read.
    public private(set) var revision = 0
    /// The planner's current day. Changes only at rollover, so every view switches days together.
    public private(set) var today: DayKey
    /// Set when saving to disk fails, so the window can say so.
    public private(set) var lastSaveError: String?

    public init(context: ModelContext, now: @escaping () -> Date = Date.init, calendar: Calendar = PlannerCalendar.make(), defaults: UserDefaults = .standard) {
        self.context = context
        self.now = now
        self.calendar = calendar
        self.defaults = defaults
        self.today = DayKey(now(), calendar: calendar)
    }

    public func save() {
        do {
            try context.save()
            lastSaveError = nil
        } catch {
            let ns = error as NSError
            lastSaveError = "Couldn't save your changes (\(ns.domain) \(ns.code)). Check that your disk isn't full."
        }
        revision += 1
    }

    // MARK: - Reading

    public func inboxTasks() -> [TaskItem] {
        _ = revision
        let all = (try? context.fetch(FetchDescriptor<TaskItem>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        return all.filter { $0.scheduledStart == nil && !$0.isDone }
    }

    public func routines() -> [Routine] {
        _ = revision
        return ((try? context.fetch(FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []).filter { !$0.isArchived }
    }

    public func allOccurrences() -> [RoutineOccurrence] {
        _ = revision
        return (try? context.fetch(FetchDescriptor<RoutineOccurrence>())) ?? []
    }

    public func task(id: UUID) -> TaskItem? {
        try? context.fetch(FetchDescriptor<TaskItem>(predicate: #Predicate { $0.id == id })).first
    }

    public func occurrence(id: UUID) -> RoutineOccurrence? {
        try? context.fetch(FetchDescriptor<RoutineOccurrence>(predicate: #Predicate { $0.id == id })).first
    }

    public func date(day: DayKey, minuteOfDay: Int) -> Date {
        var c = DateComponents(year: day.year, month: day.month, day: day.day)
        c.hour = minuteOfDay / 60
        c.minute = minuteOfDay % 60
        return calendar.date(from: c)!
    }

    public func start(of o: RoutineOccurrence) -> Date? {
        guard let dayString = o.scheduledDay, let day = DayKey(string: dayString), let minute = o.startMinuteOfDay else { return nil }
        return date(day: day, minuteOfDay: minute)
    }

    /// Everything placed on `day`, sorted by start. Skipped routines are left out.
    public func items(on day: DayKey) -> [DayEntry] {
        _ = revision
        let dayStart = day.startDate(in: calendar)
        let dayEnd = day.adding(days: 1, calendar: calendar).startDate(in: calendar)
        let tasks = ((try? context.fetch(FetchDescriptor<TaskItem>())) ?? [])
            .filter { t in t.scheduledStart.map { $0 >= dayStart && $0 < dayEnd } ?? false }
            .map(DayEntry.task)
        let dayString = day.description
        let occs = allOccurrences()
            .filter { $0.scheduledDay == dayString && !$0.isSkipped && $0.routine != nil }
            .compactMap { o in start(of: o).map { DayEntry.routine(o, start: $0) } }
        let events = (eventProvider?(day) ?? []).map { DayEntry.event($0.0, $0.1) }
        return (tasks + occs + events).sorted { a, b in
            if a.isAllDay != b.isAllDay { return a.isAllDay }
            return (a.start, a.title) < (b.start, b.title)
        }
    }

    /// Flexible and weekly routines still to be placed on `day`, in routine order.
    public func trayOccurrences(day: DayKey) -> [RoutineOccurrence] {
        let routines = routines()
        let occs = allOccurrences()
        let ids = RoutinePlanner.trayRoutineIDs(day: day, routines: routines.map(\.spec), occurrences: occs.compactMap(\.record), calendar: calendar)
        return ids.compactMap { id in
            guard let r = routines.first(where: { $0.id == id }) else { return nil }
            let key = RoutinePlanner.periodKey(for: r.kind, day: day, calendar: calendar).description
            return occs.first { $0.routine?.id == id && $0.periodKey == key }
        }
    }

    // MARK: - Tasks

    @discardableResult
    public func addTask(_ text: String) -> TaskItem? {
        let title = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        let task = TaskItem(title: title, createdAt: now())
        context.insert(task)
        save()
        return task
    }

    /// A task created straight onto the calendar, from a slot the user picked.
    @discardableResult
    public func addScheduledTask(_ text: String, start: Date, minutes: Int) -> TaskItem? {
        let title = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        let task = TaskItem(title: title, createdAt: now())
        task.scheduledStart = start
        task.durationMinutes = max(15, minutes)
        context.insert(task)
        save()
        return task
    }

    public func schedule(_ task: TaskItem, at start: Date) {
        task.scheduledStart = start
        save()
    }

    public func unschedule(_ task: TaskItem) {
        task.scheduledStart = nil
        save()
    }

    public func resize(_ task: TaskItem, minutes: Int) {
        task.durationMinutes = max(15, minutes)
        save()
    }

    public func toggleDone(_ task: TaskItem) {
        task.isDone.toggle()
        task.doneAt = task.isDone ? now() : nil
        save()
    }

    public func delete(_ task: TaskItem) {
        context.delete(task)
        save()
    }

    // MARK: - Routines

    /// Creates any routine occurrences `day` should have. Safe to call repeatedly.
    public func materialize(day: DayKey) {
        let routines = routines()
        let existing = allOccurrences().compactMap(\.record)
        let new = RoutinePlanner.occurrencesToCreate(day: day, routines: routines.map(\.spec), existing: existing, calendar: calendar)
        guard !new.isEmpty else { return }
        for n in new {
            guard let r = routines.first(where: { $0.id == n.routineID }) else { continue }
            context.insert(RoutineOccurrence(routine: r, periodKey: n.periodKey, scheduledDay: n.scheduledDay,
                                             startMinuteOfDay: n.startMinuteOfDay, durationMinutes: r.durationMinutes))
        }
        save()
    }

    public func scheduleOccurrence(_ o: RoutineOccurrence, day: DayKey, minuteOfDay: Int) {
        o.scheduledDay = day.description
        o.startMinuteOfDay = minuteOfDay
        save()
    }

    /// Places a routine on `day` if it belongs there: daily routines stay on their own day, weekly ones within their week.
    @discardableResult
    public func placeOccurrence(_ o: RoutineOccurrence, day: DayKey, minuteOfDay: Int) -> Bool {
        guard let r = o.routine else { return false }
        let key = RoutinePlanner.periodKey(for: r.kind, day: day, calendar: calendar).description
        guard key == o.periodKey else { return false }
        scheduleOccurrence(o, day: day, minuteOfDay: minuteOfDay)
        return true
    }

    public func returnToTray(_ o: RoutineOccurrence) {
        o.scheduledDay = nil
        o.startMinuteOfDay = nil
        save()
    }

    public func resize(_ o: RoutineOccurrence, minutes: Int) {
        o.durationMinutes = max(15, minutes)
        save()
    }

    public func toggleDone(_ o: RoutineOccurrence) {
        o.isDone.toggle()
        save()
    }

    public func skip(_ o: RoutineOccurrence) {
        o.isSkipped = true
        save()
    }

    @discardableResult
    public func addRoutine(title: String, kind: RoutineKind, defaultMinuteOfDay: Int?, durationMinutes: Int) -> Routine? {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let order = (routines().map(\.sortOrder).max() ?? -1) + 1
        let r = Routine(title: clean, kind: kind, defaultMinuteOfDay: kind == .fixedDaily ? (defaultMinuteOfDay ?? 9 * 60) : nil,
                        durationMinutes: max(5, durationMinutes), sortOrder: order)
        context.insert(r)
        save()
        materialize(day: today)
        return r
    }

    /// Changes a routine. Today's (or this week's) occurrence keeps its time; later ones follow the new settings.
    public func updateRoutine(_ r: Routine, title: String, kind: RoutineKind, defaultMinuteOfDay: Int?, durationMinutes: Int, isActive: Bool) {
        let oldKind = r.kind
        let currentPeriod = RoutinePlanner.periodKey(for: oldKind, day: today, calendar: calendar).description
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !clean.isEmpty { r.title = clean }
        r.kind = kind
        r.defaultMinuteOfDay = kind == .fixedDaily ? (defaultMinuteOfDay ?? r.defaultMinuteOfDay ?? 9 * 60) : nil
        r.durationMinutes = max(5, durationMinutes)
        r.isActive = isActive

        for o in r.occurrences where !o.isDone && o.periodKey > currentPeriod {
            if kind != oldKind || !isActive {
                context.delete(o)
            } else {
                o.durationMinutes = r.durationMinutes
                if kind == .fixedDaily { o.startMinuteOfDay = r.defaultMinuteOfDay }
            }
        }
        save()
        materialize(day: today)
    }

    /// Removes a routine from now on. Past days keep it, so the history stays intact.
    public func deleteRoutine(_ r: Routine) {
        let currentPeriod = RoutinePlanner.periodKey(for: r.kind, day: today, calendar: calendar).description
        for o in r.occurrences where !o.isDone && o.periodKey >= currentPeriod {
            context.delete(o)
        }
        r.isArchived = true
        r.isActive = false
        save()
    }

    public func moveRoutines(from source: IndexSet, to destination: Int) {
        var list = routines()
        let moving = source.map { list[$0] }
        let insertAt = destination - source.filter { $0 < destination }.count
        for i in source.sorted(by: >) { list.remove(at: i) }
        list.insert(contentsOf: moving, at: insertAt)
        for (i, r) in list.enumerated() { r.sortOrder = i }
        save()
    }

    // MARK: - Today at a glance

    /// Today's timed items that aren't done and haven't finished yet.
    public func remainingToday() -> [DayEntry] {
        let now = now()
        return items(on: today).filter { e in
            !e.isAllDay && e.isDone != true && e.start.addingTimeInterval(Double(e.durationMinutes) * 60) > now
        }
    }

    /// What's happening now or next.
    public func nextUp() -> DayEntry? {
        remainingToday().first
    }

    /// The day's schedule in the shape the email text needs.
    public func summaryItems(on day: DayKey) -> [SummaryItem] {
        items(on: day).map { e in
            switch e {
            case .event(let ev, let source):
                SummaryItem(title: ev.title, start: ev.start, end: ev.end, isAllDay: ev.isAllDay, kind: .event(calendarName: source.name))
            default:
                SummaryItem(title: e.title, start: e.start, end: e.start.addingTimeInterval(Double(e.durationMinutes) * 60),
                            isAllDay: false, kind: .checkable(isDone: e.isDone ?? false))
            }
        }
    }

    // MARK: - Day change

    /// On the first call of a new day: unfinished past tasks go back to the inbox, then today's routines are created.
    public func rolloverIfNeeded() {
        let today = DayKey(now(), calendar: calendar)
        if self.today != today { self.today = today }
        if let last = defaults.string(forKey: Self.lastRolloverKey).flatMap(DayKey.init(string:)), last >= today { return }
        let tasks = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        let ids = Set(CarryOver.tasksToReturn(tasks.map { TaskSnapshot(id: $0.id, scheduledStart: $0.scheduledStart, isDone: $0.isDone) },
                                              today: today, calendar: calendar))
        for t in tasks where ids.contains(t.id) {
            t.scheduledStart = nil
            t.carryOverCount += 1
        }
        defaults.set(today.description, forKey: Self.lastRolloverKey)
        save()
        materialize(day: today)
    }

    // MARK: - First launch

    /// The routines 1.0.x added on first launch, as (title, kind, minute of day, duration).
    public static let oldStarterRoutines: [(title: String, kind: RoutineKind, minute: Int?, duration: Int)] = [
        ("Wake up", .fixedDaily, 7 * 60, 15),
        ("Skincare", .fixedDaily, 7 * 60 + 15, 15),
        ("Breakfast", .fixedDaily, 7 * 60 + 30, 30),
        ("Lunch", .flexibleDaily, nil, 45),
        ("Dinner", .flexibleDaily, nil, 60),
        ("Wind down", .fixedDaily, 22 * 60, 45),
        ("Sleep", .fixedDaily, 23 * 60, 30),
        ("Laundry", .weekly, nil, 90),
    ]

    /// Routines are the user's to define. Once, this removes the starters 1.0.x added, unless they were edited.
    /// Like deleting a routine by hand, ticked days stay in history.
    public func removeUntouchedStarters() {
        guard !defaults.bool(forKey: Self.removedStartersKey) else { return }
        defaults.set(true, forKey: Self.removedStartersKey)
        guard defaults.bool(forKey: Self.didSeedKey) else { return }
        for r in routines() where Self.oldStarterRoutines.contains(where: { s in
            s.title == r.title && s.kind == r.kind && s.minute == r.defaultMinuteOfDay && s.duration == r.durationMinutes && r.isActive
        }) {
            deleteRoutine(r)
        }
    }
}
