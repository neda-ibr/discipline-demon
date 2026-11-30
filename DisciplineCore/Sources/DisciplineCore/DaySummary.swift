import Foundation

public struct SummaryItem: Sendable {
    public enum Kind: Sendable {
        case checkable(isDone: Bool)
        case event(calendarName: String)
    }

    public let title: String
    public let start: Date?
    public let end: Date?
    public let isAllDay: Bool
    public let kind: Kind

    public init(title: String, start: Date?, end: Date?, isAllDay: Bool, kind: Kind) {
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.kind = kind
    }
}

/// The plain-text schedule used by "Email my day".
public enum DaySummary {
    public static func subject(day: DayKey, calendar: Calendar) -> String {
        "My day — " + formatter("EEEE, MMMM d", calendar).string(from: day.startDate(in: calendar))
    }

    public static func plainText(day: DayKey, items: [SummaryItem], calendar: Calendar) -> String {
        let footer = "Planned with Discipline Demon"
        let placed = items.filter { $0.start != nil }
        guard !placed.isEmpty else { return "Nothing planned.\n\n" + footer }

        let sorted = placed.sorted { a, b in
            if a.isAllDay != b.isAllDay { return a.isAllDay }
            return a.start! < b.start!
        }
        let time = formatter("HH:mm", calendar)
        var lines: [String] = []
        var done = 0, total = 0
        for item in sorted {
            var when: String
            if item.isAllDay {
                when = "All day"
            } else {
                when = time.string(from: item.start!)
                if case .event = item.kind, let end = item.end { when += "–" + time.string(from: end) }
            }
            let label: String
            switch item.kind {
            case .checkable(let isDone):
                total += 1
                if isDone { done += 1 }
                label = (isDone ? "[x] " : "[ ] ") + item.title
            case .event(let name):
                label = "\(item.title) (\(name))"
            }
            lines.append(when.padding(toLength: max(13, when.count + 1), withPad: " ", startingAt: 0) + label)
        }
        var text = lines.joined(separator: "\n")
        if total > 0 { text += "\n\n\(done) of \(total) done." }
        return text + "\n\n" + footer
    }

    /// A mailto: link with no recipient, used when the Mail sharing service isn't available.
    public static func mailtoURL(subject: String, body: String) -> URL {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        func enc(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: allowed) ?? "" }
        return URL(string: "mailto:?subject=\(enc(subject))&body=\(enc(body))")!
    }

    static func formatter(_ format: String, _ calendar: Calendar) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = format
        return f
    }
}
