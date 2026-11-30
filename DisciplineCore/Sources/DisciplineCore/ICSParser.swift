import Foundation

/// A date as written in an iCal file, before it is placed on a timeline.
public enum ICSDate: Equatable, Sendable {
    case utc(Date)
    case zoned(DateComponents, TimeZone)
    case floating(DateComponents)
    case allDay(DayKey)

    /// The moment this date refers to. All-day and floating dates use the viewer's time zone.
    public func resolve(in viewerTZ: TimeZone) -> Date {
        switch self {
        case .utc(let date):
            return date
        case .zoned(let comps, let tz):
            return PlannerCalendar.make(timeZone: tz).date(from: comps)!
        case .floating(let comps):
            return PlannerCalendar.make(timeZone: viewerTZ).date(from: comps)!
        case .allDay(let day):
            return day.startDate(in: PlannerCalendar.make(timeZone: viewerTZ))
        }
    }
}

public struct ICSEvent: Equatable, Sendable {
    public var uid: String
    public var summary: String
    public var location: String?
    public var start: ICSDate
    public var end: ICSDate?
    public var duration: TimeInterval?
    public var rrule: String?
    public var exdates: [ICSDate]
    public var recurrenceID: ICSDate?
    public var isAllDay: Bool
    /// Only kept for single cancelled occurrences (with RECURRENCE-ID), to hide them.
    public var isCancelled: Bool = false
}

public enum ICSParseError: Error, Equatable {
    case notACalendar
}

public enum ICSParser {
    public static func parse(_ text: String) throws -> [ICSEvent] {
        let lines = unfold(text)
        guard lines.contains(where: { $0.uppercased() == "BEGIN:VCALENDAR" }) else { throw ICSParseError.notACalendar }

        var events: [ICSEvent] = []
        var stack: [String] = []
        var props: [(name: String, params: [String: String], value: String)] = []

        for line in lines where !line.isEmpty {
            guard let prop = splitProperty(line) else { continue }
            switch prop.name {
            case "BEGIN":
                stack.append(prop.value.uppercased())
                if prop.value.uppercased() == "VEVENT" { props = [] }
            case "END":
                if prop.value.uppercased() == "VEVENT", stack.last == "VEVENT", let e = makeEvent(props) {
                    events.append(e)
                }
                if !stack.isEmpty { stack.removeLast() }
            default:
                if stack.last == "VEVENT" { props.append(prop) }
            }
        }
        return events
    }

    // MARK: - Lines

    static func unfold(_ text: String) -> [String] {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        var out: [String] = []
        for raw in normalized.split(separator: "\n", omittingEmptySubsequences: false) {
            if let first = raw.first, first == " " || first == "\t", !out.isEmpty {
                out[out.count - 1] += raw.dropFirst()
            } else {
                out.append(String(raw))
            }
        }
        return out
    }

    /// Splits `NAME;P1=a;P2="b:c":value` into its parts.
    static func splitProperty(_ line: String) -> (name: String, params: [String: String], value: String)? {
        var inQuotes = false
        var colon: String.Index?
        for i in line.indices {
            let c = line[i]
            if c == "\"" { inQuotes.toggle() }
            if c == ":" && !inQuotes { colon = i; break }
        }
        guard let colon else { return nil }
        let head = line[..<colon]
        let value = String(line[line.index(after: colon)...])

        var parts: [String] = []
        var current = ""
        inQuotes = false
        for c in head {
            if c == "\"" { inQuotes.toggle(); continue }
            if c == ";" && !inQuotes { parts.append(current); current = ""; continue }
            current.append(c)
        }
        parts.append(current)

        var params: [String: String] = [:]
        for p in parts.dropFirst() {
            let kv = p.split(separator: "=", maxSplits: 1)
            if kv.count == 2 { params[kv[0].uppercased()] = String(kv[1]) }
        }
        return (parts[0].uppercased(), params, value)
    }

    static func unescape(_ s: String) -> String {
        var out = ""
        var escaping = false
        for c in s {
            if escaping {
                switch c {
                case "n", "N": out.append("\n")
                default: out.append(c)
                }
                escaping = false
            } else if c == "\\" {
                escaping = true
            } else {
                out.append(c)
            }
        }
        return out
    }

    // MARK: - Values

    static func parseDate(_ value: String, params: [String: String]) -> ICSDate? {
        let v = value.trimmingCharacters(in: .whitespaces)
        let digits = v.filter(\.isNumber)
        if params["VALUE"]?.uppercased() == "DATE" || (v.count == 8 && digits.count == 8) {
            guard digits.count >= 8, let y = Int(digits.prefix(4)), let m = Int(digits.dropFirst(4).prefix(2)), let d = Int(digits.dropFirst(6).prefix(2)) else { return nil }
            return .allDay(DayKey(year: y, month: m, day: d))
        }
        guard digits.count == 14 else { return nil }
        func n(_ from: Int, _ len: Int) -> Int { Int(digits.dropFirst(from).prefix(len))! }
        let comps = DateComponents(year: n(0, 4), month: n(4, 2), day: n(6, 2), hour: n(8, 2), minute: n(10, 2), second: n(12, 2))
        if v.uppercased().hasSuffix("Z") {
            return .utc(PlannerCalendar.make(timeZone: TimeZone(identifier: "UTC")!).date(from: comps)!)
        }
        if let tzid = params["TZID"], let tz = TimeZone(identifier: tzid) {
            return .zoned(comps, tz)
        }
        return .floating(comps)
    }

    /// Parses ISO 8601 durations such as `PT1H30M`, `P1D`, `P2W`.
    static func parseDuration(_ value: String) -> TimeInterval? {
        var s = Substring(value.uppercased())
        var sign: Double = 1
        if s.first == "-" { sign = -1; s = s.dropFirst() } else if s.first == "+" { s = s.dropFirst() }
        guard s.first == "P" else { return nil }
        s = s.dropFirst()
        var total: Double = 0
        var number = ""
        for c in s {
            if c.isNumber { number.append(c); continue }
            if c == "T" { continue }
            guard let n = Double(number) else { return nil }
            switch c {
            case "W": total += n * 604_800
            case "D": total += n * 86_400
            case "H": total += n * 3_600
            case "M": total += n * 60
            case "S": total += n
            default: return nil
            }
            number = ""
        }
        return sign * total
    }

    static func makeEvent(_ props: [(name: String, params: [String: String], value: String)]) -> ICSEvent? {
        func first(_ name: String) -> (name: String, params: [String: String], value: String)? {
            props.first { $0.name == name }
        }
        let isCancelled = first("STATUS")?.value.uppercased() == "CANCELLED"
        if isCancelled && first("RECURRENCE-ID") == nil { return nil }
        guard let startProp = first("DTSTART"), let start = parseDate(startProp.value, params: startProp.params) else { return nil }

        let summary = first("SUMMARY").map { unescape($0.value) }.flatMap { $0.isEmpty ? nil : $0 } ?? "(No title)"
        let exdates = props.filter { $0.name == "EXDATE" }.flatMap { p in
            p.value.split(separator: ",").compactMap { parseDate(String($0), params: p.params) }
        }
        var isAllDay = false
        if case .allDay = start { isAllDay = true }

        return ICSEvent(
            uid: first("UID")?.value ?? UUID().uuidString,
            summary: summary,
            location: first("LOCATION").map { unescape($0.value) }.flatMap { $0.isEmpty ? nil : $0 },
            start: start,
            end: first("DTEND").flatMap { parseDate($0.value, params: $0.params) },
            duration: first("DURATION").flatMap { parseDuration($0.value) },
            rrule: first("RRULE")?.value,
            exdates: exdates,
            recurrenceID: first("RECURRENCE-ID").flatMap { parseDate($0.value, params: $0.params) },
            isAllDay: isAllDay,
            isCancelled: isCancelled
        )
    }
}
