import DisciplineCore
import DisciplineStore
import SwiftUI

/// Hour grid with one column per day. Drop a task or routine on it to schedule it.
struct TimeGrid: View {
    @Environment(PlannerStore.self) private var store
    let days: [DayKey]
    let onDrop: (DragItem, DayKey, Int) -> Bool

    var body: some View {
        // Read each day's entries once per render.
        let perDay = days.map { store.items(on: $0) }
        VStack(spacing: 0) {
            allDayStrip(perDay.map { $0.filter(\.isAllDay) })
            Rectangle().fill(Theme.line).frame(height: 1)
            ScrollViewReader { proxy in
                ScrollView {
                    HStack(alignment: .top, spacing: 0) {
                        gutter
                        ForEach(Array(days.enumerated()), id: \.element) { i, day in
                            DayColumn(day: day, entries: perDay[i].filter { !$0.isAllDay }, onDrop: onDrop)
                            if day != days.last { Rectangle().fill(Theme.line).frame(width: 1) }
                        }
                    }
                    .padding(.top, 10)
                    .padding(.trailing, 16)
                }
                .scrollIndicators(.never)
                // Leave a little room above 06:00 so its label isn't cut off.
                .onAppear { proxy.scrollTo("hour-6", anchor: UnitPoint(x: 0.5, y: 0.03)) }
            }
        }
    }

    @ViewBuilder private func allDayStrip(_ perDay: [[DayEntry]]) -> some View {
        if perDay.contains(where: { !$0.isEmpty }) {
            HStack(alignment: .top, spacing: 0) {
                Text("all day").font(Theme.rounded(10)).foregroundStyle(Theme.muted).frame(width: 52, alignment: .trailing).padding(.trailing, 8)
                ForEach(Array(days.enumerated()), id: \.offset) { i, _ in
                    VStack(spacing: 2) {
                        ForEach(perDay[i]) { EntryBlock(entry: $0, height: 18) }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(2)
                }
            }
            .padding(.vertical, 4)
            .padding(.trailing, 16)
        }
    }

    private var gutter: some View {
        VStack(spacing: 0) {
            ForEach(0..<24, id: \.self) { h in
                Text(h == 0 ? "" : String(format: "%02d:00", h))
                    .font(Theme.rounded(10, .medium))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 52, height: Theme.hourHeight, alignment: .topTrailing)
                    .offset(y: -7)
                    .padding(.trailing, 8)
                    .id("hour-\(h)")
            }
        }
    }
}

private struct DayColumn: View {
    @Environment(PlannerStore.self) private var store
    let day: DayKey
    let entries: [DayEntry]
    let onDrop: (DragItem, DayKey, Int) -> Bool
    @State private var isTargeted = false
    /// The slot being picked for a new task, in minutes of the day.
    @State private var selection: ClosedRange<Int>?
    @State private var isSelecting = false
    @State private var showNewTask = false

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(0..<24, id: \.self) { _ in
                        Rectangle().fill(Theme.line).frame(height: 1)
                        Spacer().frame(height: Theme.hourHeight - 1)
                    }
                }
                // Click an empty slot, or drag across a range, to create a task there.
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { v in
                                isSelecting = true
                                showNewTask = false
                                selection = slot(from: v.startLocation.y, to: v.location.y)
                            }
                            .onEnded { _ in
                                isSelecting = false
                                showNewTask = selection != nil
                            }
                    )
                selectionBox
                ForEach(layout(entries, width: geo.size.width)) { placed in
                    EntryBlock(entry: placed.entry, height: placed.height - 1)
                        .frame(width: placed.width - 4)
                        .offset(x: placed.x + 2, y: placed.y + 1)
                }
                if day == store.today { nowLine(width: geo.size.width) }
            }
        }
        .frame(height: Theme.hourHeight * 24)
        .frame(maxWidth: .infinity)
        .onChange(of: showNewTask) { _, shown in
            if !shown && !isSelecting { selection = nil }
        }
        .background(isTargeted ? Theme.task.fill.opacity(0.5) : .clear)
        .contentShape(Rectangle())
        .dropDestination(for: DragItem.self) { items, location in
            guard let item = items.first else { return false }
            let raw = Double(location.y) / Theme.hourHeight * 60
            let snapped = Int((raw / Double(Theme.snapMinutes)).rounded(.down)) * Theme.snapMinutes
            return onDrop(item, day, min(max(0, snapped), 24 * 60 - Theme.snapMinutes))
        } isTargeted: { isTargeted = $0 }
    }

    /// Snaps a press-and-drag to 15-minute steps. A plain click picks 30 minutes.
    private func slot(from y0: CGFloat, to y1: CGFloat) -> ClosedRange<Int> {
        let step = Double(Theme.snapMinutes)
        func minutes(_ y: CGFloat) -> Double { Double(y) / Theme.hourHeight * 60 }
        var start = Int((minutes(min(y0, y1)) / step).rounded(.down) * step)
        var end = Int((minutes(max(y0, y1)) / step).rounded(.up) * step)
        if abs(y1 - y0) < 4 { end = start + 30 }
        start = min(max(0, start), 24 * 60 - Theme.snapMinutes)
        end = min(max(start + Theme.snapMinutes, end), 24 * 60)
        return start...end
    }

    @ViewBuilder private var selectionBox: some View {
        if let sel = selection {
            VStack(spacing: 0) {
                Color.clear.frame(height: CGFloat(sel.lowerBound) / 60 * Theme.hourHeight)
                RoundedRectangle(cornerRadius: 8)
                    .fill(Theme.accent.opacity(0.14))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.accent.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [5, 3])))
                    .overlay(alignment: .topLeading) {
                        Text("\(clock(sel.lowerBound)) – \(clock(sel.upperBound))")
                            .font(Theme.rounded(10, .semibold))
                            .foregroundStyle(Theme.accent)
                            .padding(6)
                    }
                    .frame(height: CGFloat(sel.upperBound - sel.lowerBound) / 60 * Theme.hourHeight)
                    .padding(.horizontal, 2)
                    .popover(isPresented: $showNewTask, arrowEdge: .trailing) {
                        NewTaskPopover(timeText: "\(clock(sel.lowerBound)) – \(clock(sel.upperBound))") { title in
                            store.addScheduledTask(title, start: store.date(day: day, minuteOfDay: sel.lowerBound),
                                                   minutes: sel.upperBound - sel.lowerBound)
                            showNewTask = false
                            selection = nil
                        }
                    }
                Spacer(minLength: 0)
            }
            .allowsHitTesting(false)
        }
    }

    private func clock(_ minute: Int) -> String {
        store.date(day: day, minuteOfDay: minute).formatted(date: .omitted, time: .shortened)
    }

    private func minuteOfDay(_ date: Date) -> Int {
        if DayKey(date, calendar: store.calendar) < day { return 0 }
        let c = store.calendar.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    private func nowLine(width: CGFloat) -> some View {
        TimelineView(.periodic(from: .now, by: 60)) { ctx in
            HStack(spacing: 0) {
                Circle().fill(Theme.accent).frame(width: 7, height: 7)
                Rectangle().fill(Theme.accent).frame(height: 1.5)
            }
            .frame(width: width + 3.5)
            .offset(x: -3.5, y: CGFloat(minuteOfDay(ctx.date)) / 60 * Theme.hourHeight - 3.5)
        }
        .allowsHitTesting(false)
    }

    struct Placed: Identifiable {
        let entry: DayEntry
        let x, y, width, height: CGFloat
        var id: String { entry.id }
    }

    /// Side-by-side lanes for overlapping entries.
    private func layout(_ entries: [DayEntry], width: CGFloat) -> [Placed] {
        let spans = entries.map { e -> (DayEntry, Int, Int) in
            let start = minuteOfDay(e.start)
            // Overnight entries stop at midnight on their first day and start at 00:00 on the next.
            let realEnd = e.start.addingTimeInterval(Double(e.durationMinutes) * 60)
            let end = DayKey(realEnd, calendar: store.calendar) > day ? 24 * 60 : minuteOfDay(realEnd)
            return (e, start, min(24 * 60, max(start + 15, end)))
        }
        var result: [Placed] = []
        var cluster: [(DayEntry, Int, Int, Int)] = []
        var laneEnds: [Int] = []
        var clusterEnd = -1

        func flush() {
            let lanes = max(1, laneEnds.count)
            let w = width / CGFloat(lanes)
            for (e, s, end, lane) in cluster {
                result.append(Placed(entry: e, x: CGFloat(lane) * w, y: CGFloat(s) / 60 * Theme.hourHeight,
                                     width: w, height: CGFloat(end - s) / 60 * Theme.hourHeight - 1))
            }
            cluster = []
            laneEnds = []
        }

        for (e, s, end) in spans.sorted(by: { $0.1 < $1.1 }) {
            if s >= clusterEnd { flush() }
            let lane = laneEnds.firstIndex { $0 <= s } ?? laneEnds.count
            if lane == laneEnds.count { laneEnds.append(end) } else { laneEnds[lane] = end }
            cluster.append((e, s, end, lane))
            clusterEnd = max(clusterEnd, end)
        }
        flush()
        return result
    }
}

/// Name a task for the slot you picked.
private struct NewTaskPopover: View {
    let timeText: String
    let onAdd: (String) -> Void
    @State private var title = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("New task · \(timeText)")
                .font(Theme.rounded(11, .semibold))
                .foregroundStyle(Theme.muted)
            TextField("What's it for?", text: $title)
                .textFieldStyle(.plain)
                .font(Theme.rounded(14))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line))
                .focused($focused)
                .onSubmit(add)
            HStack {
                Spacer()
                Button("Add", action: add)
                    .buttonStyle(SoftButtonStyle(isOn: true))
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(14)
        .frame(width: 260)
        .background(Theme.paper)
        .preferredColorScheme(.light)
        .onAppear { focused = true }
    }

    private func add() {
        guard !title.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        onAdd(title)
    }
}
