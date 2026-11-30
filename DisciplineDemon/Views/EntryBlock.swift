import DisciplineStore
import SwiftUI

/// One block on the calendar: a task, a routine, or a calendar event.
struct EntryBlock: View {
    @Environment(PlannerStore.self) private var store
    let entry: DayEntry
    let height: CGFloat
    @State private var resizeDelta: CGFloat = 0

    private var color: Color {
        switch entry {
        case .task: Theme.task
        case .routine: Theme.routine
        case .event(_, let source): Color(hex: source.colorHex)
        }
    }

    private var timeText: String {
        let f = Date.FormatStyle(date: .omitted, time: .shortened)
        return entry.start.formatted(f)
    }

    var body: some View {
        let done = entry.isDone ?? false
        HStack(alignment: .top, spacing: 6) {
            if entry.isDone != nil {
                Button { toggle() } label: {
                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(color)
                }
                .buttonStyle(.plain)
                .help(done ? "Mark as not done" : "Mark as done")
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.title)
                    .strikethrough(done)
                    .lineLimit(height > 40 ? 2 : 1)
                if height > 30 {
                    Text(timeText).font(.caption2).foregroundStyle(.secondary)
                }
            }
            .font(.callout)
            .foregroundStyle(done ? .secondary : .primary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, height < 20 ? 0 : 3)
        .frame(maxWidth: .infinity, minHeight: max(10, height + resizeDelta), maxHeight: max(10, height + resizeDelta), alignment: .topLeading)
        .clipped()
        .background(color.opacity(done ? 0.10 : 0.22), in: RoundedRectangle(cornerRadius: 5))
        .overlay(alignment: .leading) {
            Rectangle().fill(color).frame(width: 3).clipShape(RoundedRectangle(cornerRadius: 1.5))
        }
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
