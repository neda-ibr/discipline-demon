import DisciplineStore
import SwiftUI

/// One block on the calendar: a task, a routine, or a calendar event.
struct EntryBlock: View {
    @Environment(PlannerStore.self) private var store
    let entry: DayEntry
    let height: CGFloat
    @State private var resizeDelta: CGFloat = 0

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
        .overlay(alignment: .bottom) { resizeHandle }
        .modifier(DraggableIfMovable(entry: entry))
        .contextMenu { menu }
    }

    @ViewBuilder private var resizeHandle: some View {
        // Only on blocks tall enough that the handle doesn't take over moving them.
        if entry.isDone != nil && height >= 22 {
            Color.clear
                .frame(height: 4)
                .contentShape(Rectangle())
                .onHover { inside in
                    if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
                }
                .highPriorityGesture(
                    DragGesture()
                        .onChanged { resizeDelta = $0.translation.height }
                        .onEnded { _ in
                            let total = (height + resizeDelta) / Theme.hourHeight * 60
                            let snapped = Int((total / Double(Theme.snapMinutes)).rounded()) * Theme.snapMinutes
                            resizeDelta = 0
                            switch entry {
                            case .task(let t): store.resize(t, minutes: snapped)
                            case .routine(let o, _): store.resize(o, minutes: snapped)
                            case .event: break
                            }
                        }
                )
        }
    }

    @ViewBuilder private var menu: some View {
        switch entry {
        case .task(let t):
            Button("Move to Inbox") { store.unschedule(t) }
            Button("Delete", role: .destructive) { store.delete(t) }
        case .routine(let o, _):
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
