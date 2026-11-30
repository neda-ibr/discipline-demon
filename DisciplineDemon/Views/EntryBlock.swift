import DisciplineStore
import SwiftUI

/// One block on the calendar: a task, a routine, or a calendar event.
struct EntryBlock: View {
    @Environment(PlannerStore.self) private var store
    let entry: DayEntry
    let height: CGFloat
    @State private var resizeDelta: CGFloat = 0
    @State private var hovering = false
    @State private var isResizing = false

    private static let lengths = [15, 30, 45, 60, 90, 120, 180, 240]

    private var canResize: Bool { entry.isDone != nil }

    /// The length the block would have if the resize drag ended now, snapped to 15 minutes.
    private var resizedMinutes: Int {
        let total = (height + 2 + resizeDelta) / Theme.hourHeight * 60
        return max(Theme.snapMinutes, Int((total / Double(Theme.snapMinutes)).rounded()) * Theme.snapMinutes)
    }

    private var tint: Theme.Tint {
        switch entry {
        case .task: Theme.task
        case .routine(let o, _): Theme.tint(for: o.routine?.kind)
        case .event(_, let source):
            Theme.Tint(fill: Color(hex: source.colorHex).opacity(0.16), ink: Color(hex: source.colorHex))
        }
    }

    private var timeText: String {
        let f = Date.FormatStyle(date: .omitted, time: .shortened)
        let end = entry.start.addingTimeInterval(Double(entry.durationMinutes) * 60)
        return "\(entry.start.formatted(f)) – \(end.formatted(f))"
    }

    var body: some View {
        let done = entry.isDone ?? false
        let h = max(12, height + resizeDelta)
        let compact = h < 30
        HStack(alignment: compact ? .center : .top, spacing: 6) {
            if entry.isDone != nil {
                Button { toggle() } label: {
                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: compact ? 11 : 13))
                        .foregroundStyle(tint.ink)
                }
                .buttonStyle(.plain)
                .help(done ? "Mark as not done" : "Mark as done")
            }
            if compact {
                // Drop the time first when the column is narrow, so the name stays readable.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        Text(entry.title).font(Theme.rounded(11, .medium))
                        Text(entry.start.formatted(date: .omitted, time: .shortened))
                            .font(Theme.rounded(10))
                            .foregroundStyle(Theme.muted)
                    }
                    Text(entry.title).font(Theme.rounded(11, .medium))
                }
                .lineLimit(1)
                .strikethrough(done)
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.title)
                        .font(Theme.rounded(12, .semibold))
                        .strikethrough(done)
                        .lineLimit(h > 50 ? 2 : 1)
                    Text(timeText).font(Theme.rounded(10)).foregroundStyle(Theme.muted)
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.ink.opacity(done ? 0.45 : 1))
        .padding(.horizontal, 8)
        .padding(.vertical, compact ? 0 : 5)
        .frame(maxWidth: .infinity, minHeight: h, maxHeight: h, alignment: compact ? .leading : .topLeading)
        .background(tint.fill.opacity(done ? 0.5 : 1), in: RoundedRectangle(cornerRadius: compact ? 5 : 8))
        .clipShape(RoundedRectangle(cornerRadius: compact ? 5 : 8))
        .overlay(alignment: .bottomTrailing) {
            if isResizing {
                Text(Self.lengthText(resizedMinutes))
                    .font(Theme.rounded(10, .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(tint.ink, in: Capsule())
                    .padding(4)
            }
        }
        .overlay(alignment: .bottom) { resizeHandle(h) }
        .onHover { hovering = $0 }
        .modifier(DraggableIfMovable(entry: entry))
        .contextMenu { menu }
    }

    /// A grab bar along the bottom edge: drag it to change the length.
    @ViewBuilder private func resizeHandle(_ h: CGFloat) -> some View {
        if canResize {
            ZStack {
                Color.clear
                if hovering || isResizing {
                    Capsule().fill(tint.ink.opacity(0.55)).frame(width: 26, height: 4)
                }
            }
            // Short blocks keep most of their area for moving them.
            .frame(height: min(10, max(5, h / 3)))
            .contentShape(Rectangle())
            .onHover { inside in
                if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
            }
            .help("Drag to change the length")
            .highPriorityGesture(
                DragGesture(minimumDistance: 1)
                    .onChanged {
                        isResizing = true
                        resizeDelta = $0.translation.height
                    }
                    .onEnded { _ in
                        setLength(resizedMinutes)
                        resizeDelta = 0
                        isResizing = false
                    }
            )
        }
    }

    private func setLength(_ minutes: Int) {
        switch entry {
        case .task(let t): store.resize(t, minutes: minutes)
        case .routine(let o, _): store.resize(o, minutes: minutes)
        case .event: break
        }
    }

    static func lengthText(_ m: Int) -> String {
        if m < 60 { return "\(m) min" }
        return m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min"
    }

    @ViewBuilder private var lengthMenu: some View {
        Menu("Length") {
            ForEach(Self.lengths, id: \.self) { m in
                Button {
                    setLength(m)
                } label: {
                    if m == entry.durationMinutes { Label(Self.lengthText(m), systemImage: "checkmark") } else { Text(Self.lengthText(m)) }
                }
            }
        }
    }

    @ViewBuilder private var menu: some View {
        switch entry {
        case .task(let t):
            lengthMenu
            Button("Move to Inbox") { store.unschedule(t) }
            Button("Delete", role: .destructive) { store.delete(t) }
        case .routine(let o, _):
            lengthMenu
            Button("Skip today") { store.skip(o) }
            if o.routine?.kind != .fixedDaily {
                Button("Back to tray") { store.returnToTray(o) }
            }
        case .event(let e, let source):
            Text(source.name)
            if let location = e.location { Text(location) }
        }
    }

    private func toggle() {
        switch entry {
        case .task(let t): store.toggleDone(t)
        case .routine(let o, _): store.toggleDone(o)
        case .event: break
        }
    }
}

private struct DraggableIfMovable: ViewModifier {
    let entry: DayEntry
    func body(content: Content) -> some View {
        switch entry {
        case .task(let t): content.draggable(DragItem.task(t.id))
        case .routine(let o, _): content.draggable(DragItem.occurrence(o.id))
        case .event: content
        }
    }
}
