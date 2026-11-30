import DisciplineCore
import DisciplineStore
import SwiftUI

enum CalendarMode: String, CaseIterable, Identifiable {
    case day = "Day", week = "Week"
    var id: String { rawValue }
}

struct MainView: View {
    @Environment(PlannerStore.self) private var store
    @Environment(CalendarSync.self) private var sync
    @State private var selectedDay: DayKey?
    @State private var mode: CalendarMode = .day

    var body: some View {
        let day = selectedDay ?? store.today
        NavigationSplitView {
            List {
                InboxView()
                TrayView(day: mode == .day ? day : store.today)
            }
            .listStyle(.sidebar)
            // Drop a block anywhere on the sidebar to take it off the calendar.
            .dropDestination(for: DragItem.self) { items, _ in
                switch items.first {
                case .task(let id)?:
                    guard let t = store.task(id: id) else { return false }
                    store.unschedule(t)
                    return true
                case .occurrence(let id)?:
                    guard let o = store.occurrence(id: id), o.routine?.kind != .fixedDaily else { return false }
                    store.returnToTray(o)
                    return true
                case nil:
                    return false
                }
            }
            .navigationSplitViewColumnWidth(min: 220, ideal: 260)
        } detail: {
            VStack(spacing: 0) {
                if let error = store.lastSaveError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.callout)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                        .background(.orange.opacity(0.15))
                }
                header(day)
                Divider()
                switch mode {
                case .day: TimeGrid(days: [day], onDrop: handleDrop)
                case .week: WeekView(days: weekDays(day), onDrop: handleDrop)
                }
            }
        }
        .task(id: day) { materialize(day) }
        .task(id: mode) { materialize(day) }
        .frame(minWidth: 820, minHeight: 560)
    }

    private func header(_ day: DayKey) -> some View {
        HStack {
            Button { move(day, by: -1) } label: { Image(systemName: "chevron.left") }
                .help("Previous")
            Button("Today") { selectedDay = nil }
            Button { move(day, by: 1) } label: { Image(systemName: "chevron.right") }
                .help("Next")
            Text(title(day)).font(.title2.bold()).padding(.leading, 8)
            Spacer()
            Button { emailDay(store, day: day) } label: { Label("Email my day", systemImage: "envelope") }
                .help("Open a new email with this day's schedule")
            Button { Task { await sync.refreshAll() } } label: { Image(systemName: "arrow.clockwise") }
                .help("Refresh calendars")
                .disabled(sync.isRefreshing)
            Picker("View", selection: $mode) {
                ForEach(CalendarMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 140)
        }
        .padding(10)
    }

    private func title(_ day: DayKey) -> String {
        let date = day.startDate(in: store.calendar)
        if mode == .week {
            let monday = weekStart(of: day, calendar: store.calendar).startDate(in: store.calendar)
            return "Week of " + monday.formatted(.dateTime.month(.wide).day())
        }
        return date.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    private func move(_ day: DayKey, by step: Int) {
        selectedDay = day.adding(days: mode == .week ? step * 7 : step, calendar: store.calendar)
    }

    private func weekDays(_ day: DayKey) -> [DayKey] {
        let monday = weekStart(of: day, calendar: store.calendar)
        return (0..<7).map { monday.adding(days: $0, calendar: store.calendar) }
    }

    private func materialize(_ day: DayKey) {
        for d in mode == .week ? weekDays(day) : [day] { store.materialize(day: d) }
    }

    private func handleDrop(_ item: DragItem, _ day: DayKey, _ minute: Int) -> Bool {
        switch item {
        case .task(let id):
            guard let t = store.task(id: id) else { return false }
            store.schedule(t, at: store.date(day: day, minuteOfDay: minute))
            return true
        case .occurrence(let id):
            guard let o = store.occurrence(id: id) else { return false }
            return store.placeOccurrence(o, day: day, minuteOfDay: minute)
        }
    }
}
