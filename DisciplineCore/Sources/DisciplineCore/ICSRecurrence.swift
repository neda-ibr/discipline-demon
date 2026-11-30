import Foundation

/// One concrete occurrence of a calendar event, ready to draw.
public struct EventInstance: Equatable, Sendable {
    public let uid: String
    public let title: String
    public let location: String?
    public let start: Date
    public let end: Date
    public let isAllDay: Bool

    public init(uid: String, title: String, location: String?, start: Date, end: Date, isAllDay: Bool) {
        self.uid = uid
        self.title = title
        self.location = location
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
    }
}

public enum ICSRecurrence {
    static let maxInstances = 2_000
    static let maxPeriods = 100_000
    static let supportedParts: Set<String> = ["FREQ", "INTERVAL", "COUNT", "UNTIL", "BYDAY", "BYMONTHDAY", "WKST"]
    static let weekdayCodes = ["SU": 1, "MO": 2, "TU": 3, "WE": 4, "TH": 5, "FR": 6, "SA": 7]

    public static func expand(_ events: [ICSEvent], in range: DateInterval, viewerTimeZone: TimeZone) -> [EventInstance] {
        let overrides = events.filter { $0.recurrenceID != nil }
        let overrideKeys = Set(overrides.map { OverrideKey(uid: $0.uid, start: $0.recurrenceID!.resolve(in: viewerTimeZone)) })

        var out: [EventInstance] = []
        for e in events where e.recurrenceID == nil {
            let excluded = Set(e.exdates.map { $0.resolve(in: viewerTimeZone) })
            for inst in instances(of: e, in: range, viewerTimeZone: viewerTimeZone) {
                if excluded.contains(inst.start) { continue }
                if overrideKeys.contains(OverrideKey(uid: e.uid, start: inst.start)) { continue }
                if overlaps(inst, range) { out.append(inst) }
            }
        }
        for o in overrides where !o.isCancelled {
            if let inst = instances(of: o, in: range, viewerTimeZone: viewerTimeZone, ignoreRule: true).first, overlaps(inst, range) {
                out.append(inst)
            }
        }
        return out.sorted { ($0.start, $0.title) < ($1.start, $1.title) }
    }

    struct OverrideKey: Hashable {
        let uid: String
        let start: Date
    }

    static func overlaps(_ i: EventInstance, _ range: DateInterval) -> Bool {
        if i.end > i.start { return i.start < range.end && i.end > range.start }
        return i.start >= range.start && i.start < range.end
    }

    /// The time zone recurrence is computed in, so wall-clock times hold across DST.
    static func generationZone(_ d: ICSDate, viewer: TimeZone) -> TimeZone {
        switch d {
        case .zoned(_, let tz): return tz
        case .utc: return TimeZone(identifier: "UTC")!
        case .floating, .allDay: return viewer
        }
    }

    /// Instances up to the end of `range`; ones that finish before it starts are dropped but still counted for COUNT.
    static func instances(of e: ICSEvent, in range: DateInterval, viewerTimeZone: TimeZone, ignoreRule: Bool = false) -> [EventInstance] {
        let limit = range.end
        let tz = generationZone(e.start, viewer: viewerTimeZone)
        let cal = PlannerCalendar.make(timeZone: tz)
        let first = e.start.resolve(in: viewerTimeZone)

        let length: TimeInterval
        if let end = e.end {
            length = max(0, end.resolve(in: viewerTimeZone).timeIntervalSince(first))
        } else if let d = e.duration {
            length = max(0, d)
        } else {
            length = e.isAllDay ? 86_400 : 0
        }

        func make(_ start: Date) -> EventInstance {
            // All-day spans are whole days so DST doesn't shorten them.
            let end = e.isAllDay
                ? cal.date(byAdding: .day, value: max(1, Int((length / 86_400).rounded())), to: start)!
                : start.addingTimeInterval(length)
            return EventInstance(uid: e.uid, title: e.summary, location: e.location, start: start, end: end, isAllDay: e.isAllDay)
        }

        guard !ignoreRule, let ruleText = e.rrule, let rule = parseRule(ruleText) else { return [make(first)] }

        let wall = cal.dateComponents([.hour, .minute, .second], from: first)
        let firstDay = DayKey(first, calendar: cal)
        let until = rule.until?.resolve(in: tz)

        var results: [EventInstance] = []
        var counted = 0
        var period = 0
        while period < maxPeriods {
            let candidates = candidateDays(rule: rule, firstDay: firstDay, period: period, calendar: cal)
            period += 1
            var pastLimit = false
            for day in candidates where day >= firstDay {
                var comps = DateComponents(year: day.year, month: day.month, day: day.day)
                comps.hour = wall.hour; comps.minute = wall.minute; comps.second = wall.second
                guard let start = cal.date(from: comps) else { continue }
                if let until, start > until { return results }
                if start >= limit { pastLimit = true; break }
                counted += 1
                let inst = make(start)
                if inst.end > range.start || inst.start >= range.start { results.append(inst) }
                if let count = rule.count, counted >= count { return results }
                if results.count >= maxInstances { return results }
            }
            if pastLimit { break }
        }
        return results
    }

    struct Rule {
        enum Freq { case daily, weekly, monthly, yearly }
        var freq: Freq
        var interval = 1
        var count: Int?
        var until: ICSDate?
        var byDay: [(ordinal: Int, weekday: Int)] = []
        var byMonthDay: [Int] = []
        var weekStart = 2
    }

    static func parseRule(_ text: String) -> Rule? {
        var parts: [String: String] = [:]
        for p in text.split(separator: ";") {
            let kv = p.split(separator: "=", maxSplits: 1)
            guard kv.count == 2 else { return nil }
            parts[kv[0].uppercased()] = String(kv[1])
        }
        guard Set(parts.keys).isSubset(of: supportedParts) else { return nil }
        let freq: Rule.Freq
        switch parts["FREQ"]?.uppercased() {
        case "DAILY": freq = .daily
        case "WEEKLY": freq = .weekly
        case "MONTHLY": freq = .monthly
        case "YEARLY": freq = .yearly
        default: return nil
        }
        var rule = Rule(freq: freq)
        if let i = parts["INTERVAL"].flatMap(Int.init), i > 0 { rule.interval = i }
        rule.count = parts["COUNT"].flatMap(Int.init)
        if let u = parts["UNTIL"] { rule.until = ICSParser.parseDate(u, params: [:]) }
        if let w = parts["WKST"].flatMap({ weekdayCodes[$0.uppercased()] }) { rule.weekStart = w }
        if let bd = parts["BYDAY"] {
            for item in bd.split(separator: ",") {
                let s = item.uppercased()
                guard let wd = weekdayCodes[String(s.suffix(2))] else { return nil }
                let ord = Int(s.dropLast(2)) ?? 0
                rule.byDay.append((ord, wd))
            }
        }
        if let md = parts["BYMONTHDAY"] {
            rule.byMonthDay = md.split(separator: ",").compactMap { Int($0) }
        }
        // Daily or yearly rules filtered by weekday aren't supported; fall back to one instance.
        if !rule.byDay.isEmpty && (freq == .daily || freq == .yearly) { return nil }
        return rule
    }

    /// Candidate days in the `period`-th interval step, in order.
    static func candidateDays(rule: Rule, firstDay: DayKey, period: Int, calendar cal: Calendar) -> [DayKey] {
        let step = period * rule.interval
        let base = firstDay.startDate(in: cal)
        switch rule.freq {
        case .daily:
            return [firstDay.adding(days: step, calendar: cal)]
        case .weekly:
            let wd = cal.component(.weekday, from: base)
            let back = (wd - rule.weekStart + 7) % 7
            let weekBegin = firstDay.adding(days: -back + step * 7, calendar: cal)
            let days = rule.byDay.isEmpty ? [wd] : rule.byDay.map(\.weekday)
            return days.map { d in weekBegin.adding(days: (d - rule.weekStart + 7) % 7, calendar: cal) }.sorted()
        case .monthly:
            guard let monthDate = cal.date(byAdding: .month, value: step, to: cal.date(from: DateComponents(year: firstDay.year, month: firstDay.month, day: 1))!) else { return [] }
            let y = cal.component(.year, from: monthDate), m = cal.component(.month, from: monthDate)
            let daysInMonth = cal.range(of: .day, in: .month, for: monthDate)!.count
            var result: [DayKey] = []
            if !rule.byDay.isEmpty {
                for (ord, wd) in rule.byDay {
                    let matches = (1...daysInMonth).filter { d in
                        cal.component(.weekday, from: cal.date(from: DateComponents(year: y, month: m, day: d))!) == wd
                    }
                    if ord == 0 {
                        result += matches.map { DayKey(year: y, month: m, day: $0) }
                    } else {
                        let idx = ord > 0 ? ord - 1 : matches.count + ord
                        if matches.indices.contains(idx) { result.append(DayKey(year: y, month: m, day: matches[idx])) }
                    }
                }
            } else {
                let days = rule.byMonthDay.isEmpty ? [firstDay.day] : rule.byMonthDay
                for d in days {
                    let actual = d > 0 ? d : daysInMonth + d + 1
                    if (1...daysInMonth).contains(actual) { result.append(DayKey(year: y, month: m, day: actual)) }
                }
            }
            return result.sorted()
        case .yearly:
            let y = firstDay.year + step
            let comps = DateComponents(year: y, month: firstDay.month, day: firstDay.day)
            guard let d = cal.date(from: comps), cal.component(.day, from: d) == firstDay.day else { return [] }
            return [DayKey(year: y, month: firstDay.month, day: firstDay.day)]
        }
    }
}
