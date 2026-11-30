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
            ScrollViewReader { proxy in
                ScrollView {
                    HStack(alignment: .top, spacing: 0) {
                        gutter
                        ForEach(Array(days.enumerated()), id: \.element) { i, day in
                            DayColumn(day: day, entries: perDay[i].filter { !$0.isAllDay }, onDrop: onDrop)
                            if day != days.last { Divider() }
                        }
                    }
                    .padding(.top, 8)
                }
                .onAppear { proxy.scrollTo("hour-6", anchor: .top) }
            }
        }
    }

    @ViewBuilder private func allDayStrip(_ perDay: [[DayEntry]]) -> some View {
        if perDay.contains(where: { !$0.isEmpty }) {
            HStack(alignment: .top, spacing: 0) {
                Text("all-day").font(.caption2).foregroundStyle(.secondary).frame(width: 52, alignment: .trailing).padding(.trailing, 4)
                ForEach(Array(days.enumerated()), id: \.offset) { i, _ in
                    VStack(spacing: 2) {
                        ForEach(perDay[i]) { EntryBlock(entry: $0, height: 18) }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(2)
                }
            }
            .padding(.vertical, 4)
            Divider()
        }
    }

    private var gutter: some View {
        VStack(spacing: 0) {
            ForEach(0..<24, id: \.self) { h in
                Text(h == 0 ? "" : String(format: "%02d:00", h))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(width: 52, height: Theme.hourHeight, alignment: .topTrailing)
                    .offset(y: -6)
                    .padding(.trailing, 4)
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

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(0..<24, id: \.self) { _ in
                        Rectangle().fill(Color.secondary.opacity(0.15)).frame(height: 1)
                        Spacer().frame(height: Theme.hourHeight - 1)
                    }
                }
                ForEach(layout(entries, width: geo.size.width)) { placed in
                    EntryBlock(entry: placed.entry, height: placed.height)
                        .frame(width: placed.width - 2)
                        .offset(x: placed.x + 1, y: placed.y)
                }
                if day == store.today { nowLine(width: geo.size.width) }
            }
        }
        .frame(height: Theme.hourHeight * 24)
        .frame(maxWidth: .infinity)
        .background(isTargeted ? Color.accentColor.opacity(0.06) : .clear)
        .contentShape(Rectangle())
        .dropDestination(for: DragItem.self) { items, location in
            guard let item = items.first else { return false }
            let raw = Double(location.y) / Theme.hourHeight * 60
            let snapped = Int((raw / Double(Theme.snapMinutes)).rounded(.down)) * Theme.snapMinutes
            return onDrop(item, day, min(max(0, snapped), 24 * 60 - Theme.snapMinutes))
        } isTargeted: { isTargeted = $0 }
    }

    private func minuteOfDay(_ date: Date) -> Int {
        if DayKey(date, calendar: store.calendar) < day { return 0 }
        let c = store.calendar.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    private func nowLine(width: CGFloat) -> some View {
        TimelineView(.periodic(from: .now, by: 60)) { ctx in
            Rectangle().fill(Color.red.opacity(0.7)).frame(width: width, height: 1.5)
                .offset(y: CGFloat(minuteOfDay(ctx.date)) / 60 * Theme.hourHeight)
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
