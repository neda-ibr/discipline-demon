import Foundation
import Observation
import SwiftData
import DisciplineCore

/// Downloads read-only calendars from their iCal links and turns them into events for a day.
/// A failed download keeps the last good copy, so the calendar still shows offline.
@MainActor @Observable
public final class CalendarSync {
    public typealias Loader = @Sendable (URL) async throws -> (Data, URLResponse)

    public static let notACalendarMessage = "That link isn't a calendar. Use the \u{201C}Secret address in iCal format\u{201D}."
    public static let unreachableMessage = "Couldn't reach this calendar."
    public static let badURLMessage = "That doesn't look like a web address."
    public static let refreshInterval: TimeInterval = 30 * 60

    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let load: Loader
    @ObservationIgnored private var parsed: [UUID: (raw: String, events: [ICSEvent])] = [:]
    @ObservationIgnored private var weekCache: [String: [EventInstance]] = [:]
    @ObservationIgnored private var inFlight: Set<UUID> = []
    @ObservationIgnored private var timer: Timer?
    public private(set) var revision = 0
    public private(set) var isRefreshing = false
    /// How many times calendar files were expanded into events (for tests).
    @ObservationIgnored public private(set) var expansionCount = 0

    public init(context: ModelContext, calendar: Calendar = PlannerCalendar.make(),
                load: @escaping Loader = { try await URLSession.shared.data(from: $0) }) {
        self.context = context
        self.calendar = calendar
        self.load = load
    }

    public func sources() -> [CalendarSource] {
        _ = revision
        return (try? context.fetch(FetchDescriptor<CalendarSource>(sortBy: [SortDescriptor(\.name)]))) ?? []
    }

    /// Accepts webcal:// links (Apple's name for the same thing) and plain https.
    public static func normalizedURL(_ text: String) -> URL? {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasPrefix("webcal://") { s = "https://" + s.dropFirst("webcal://".count) }
        guard let url = URL(string: s), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme), url.host != nil else { return nil }
        return url
    }

    @discardableResult
    public func add(name: String, url: String, colorHex: String) -> CalendarSource {
        let s = CalendarSource(name: name.trimmingCharacters(in: .whitespaces).isEmpty ? "Calendar" : name, icsURL: url, colorHex: colorHex)
        context.insert(s)
        changed()
        return s
    }

    public func remove(_ s: CalendarSource) {
        parsed[s.id] = nil
        inFlight.remove(s.id)
        context.delete(s)
        changed()
    }

    public func refresh(_ source: CalendarSource) async {
        let id = source.id
        guard !inFlight.contains(id) else { return }
        guard let url = Self.normalizedURL(source.icsURL) else {
            source.lastError = Self.badURLMessage
            changed()
            return
        }
        inFlight.insert(id)
        defer { inFlight.remove(id) }
        do {
            let (data, response) = try await load(url)
            // The calendar may have been removed while downloading.
            guard inFlight.contains(id), let s = self.source(id: id) else { return }
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                s.lastError = Self.unreachableMessage
            } else if let text = String(data: data, encoding: .utf8), text == s.rawICS {
                // Same file as before: keep the expanded events.
                s.lastFetchedAt = Date()
                let hadError = s.lastError != nil
                s.lastError = nil
                changed(clearCache: hadError)
                return
            } else if let text = String(data: data, encoding: .utf8), let events = try? ICSParser.parse(text) {
                s.rawICS = text
                s.lastFetchedAt = Date()
                s.lastError = nil
                parsed[s.id] = (text, events)
            } else {
                s.lastError = Self.notACalendarMessage
            }
        } catch {
            guard let s = self.source(id: id) else { return }
            s.lastError = Self.unreachableMessage
        }
        changed()
    }

    private func source(id: UUID) -> CalendarSource? {
        try? context.fetch(FetchDescriptor<CalendarSource>(predicate: #Predicate { $0.id == id })).first
    }

    public func refreshAll() async {
        isRefreshing = true
        for s in sources() { await refresh(s) }
        isRefreshing = false
    }

    /// Refreshes now and then every 30 minutes.
    public func start() {
        Task { await refreshAll() }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: Self.refreshInterval, repeats: true) { _ in
            Task { @MainActor [weak self] in await self?.refreshAll() }
        }
    }

    /// Events from enabled calendars that touch `day`. Each calendar is expanded once per week and cached.
    public func instances(on day: DayKey) -> [(EventInstance, CalendarSource)] {
        _ = revision
        let dayStart = day.startDate(in: calendar)
        let dayEnd = day.adding(days: 1, calendar: calendar).startDate(in: calendar)
        let monday = weekStart(of: day, calendar: calendar)
        var out: [(EventInstance, CalendarSource)] = []
        for s in sources() where s.isEnabled {
            let key = "\(s.id)|\(monday)"
            let week: [EventInstance]
            if let cached = weekCache[key] {
                week = cached
            } else {
                expansionCount += 1
                let range = DateInterval(start: monday.startDate(in: calendar), end: monday.adding(days: 7, calendar: calendar).startDate(in: calendar))
                week = ICSRecurrence.expand(events(for: s), in: range, viewerTimeZone: calendar.timeZone)
                weekCache[key] = week
            }
            out += week.filter { e in
                e.end > e.start ? (e.start < dayEnd && e.end > dayStart) : (e.start >= dayStart && e.start < dayEnd)
            }.map { ($0, s) }
        }
        return out
    }

    private func events(for s: CalendarSource) -> [ICSEvent] {
        guard let raw = s.rawICS else { return [] }
        if let p = parsed[s.id], p.raw == raw { return p.events }
        let events = (try? ICSParser.parse(raw)) ?? []
        parsed[s.id] = (raw, events)
        return events
    }

    public func changed(clearCache: Bool = true) {
        if clearCache { weekCache = [:] }
        try? context.save()
        revision += 1
    }
}
