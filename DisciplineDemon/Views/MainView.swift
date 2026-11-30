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
    @State private var sidebarTargeted = false
    @State private var showRoutines = false

    var body: some View {
        let day = selectedDay ?? store.today
        HStack(spacing: 0) {
            sidebar(day)
            Rectangle().fill(Theme.line).frame(width: 1)
            VStack(spacing: 0) {
                if let error = store.lastSaveError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(Theme.rounded(12))
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(Theme.task.fill)
                }
                header(day)
                switch mode {
                case .day: TimeGrid(days: [day], onDrop: handleDrop)
                case .week: WeekView(days: weekDays(day), onDrop: handleDrop)
                }
            }
            .background(Theme.paper)
        }
        .background(Theme.paper)
        .ignoresSafeArea(.container, edges: .top)
        .preferredColorScheme(.light)
        .task(id: day) { materialize(day) }
        .task(id: mode) { materialize(day) }
        .sheet(isPresented: $showRoutines) { RoutinesSheet(day: day) }
        .frame(minWidth: 860, minHeight: 580)
    }

    private func sidebar(_ day: DayKey) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                InboxView()
                TrayView(day: mode == .day ? day : store.today) { showRoutines = true }
            }
            .padding(.horizontal, 16)
            .padding(.top, 52)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.never)
        .frame(width: 280)
        .background(sidebarTargeted ? Theme.task.fill.opacity(0.6) : Theme.sidebar)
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
        } isTargeted: { sidebarTargeted = $0 }
    }

    private func header(_ day: DayKey) -> some View {
        let (small, big) = titles(day)
        return HStack(alignment: .bottom, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(small.uppercased())
                    .font(Theme.rounded(11, .semibold))
                    .kerning(0.8)
                    .foregroundStyle(day == store.today && mode == .day ? Theme.accent : Theme.muted)
                Text(big)
                    .font(Theme.rounded(26, .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
            }
            Spacer(minLength: 12)
            Button { move(day, by: -1) } label: { Image(systemName: "chevron.left") }
                .buttonStyle(SoftIconButtonStyle())
                .help("Previous")
            Button("Today") { selectedDay = nil }
                .buttonStyle(SoftButtonStyle())
            Button { move(day, by: 1) } label: { Image(systemName: "chevron.right") }
                .buttonStyle(SoftIconButtonStyle())
                .help("Next")
            Button { emailDay(store, day: day) } label: { Label("Email my day", systemImage: "envelope") }
                .buttonStyle(SoftButtonStyle())
                .help("Open a new email with this day's schedule")
                .padding(.leading, 6)
            HStack(spacing: 4) {
                ForEach(CalendarMode.allCases) { m in
                    Button(m.rawValue) { mode = m }
                        .buttonStyle(SoftButtonStyle(isOn: mode == m))
                }
            }
            .padding(.leading, 6)
            Menu {
                Button("Refresh Calendars") { Task { await sync.refreshAll() } }
                    .disabled(sync.isRefreshing)
                Divider()
                Button("Routines…") { showRoutines = true }
                SettingsLink { Text("Calendars & Settings…") }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(SoftIconButtonStyle())
            .fixedSize()
            .help("More")
        }
        .padding(.horizontal, 20)
        .padding(.top, 34)
        .padding(.bottom, 12)
    }

    /// A small line over a big one: "Monday" / "30 November", or "Week of" / "30 November".
    private func titles(_ day: DayKey) -> (String, String) {
        let date = day.startDate(in: store.calendar)
        if mode == .week {
            let monday = weekStart(of: day, calendar: store.calendar).startDate(in: store.calendar)
            return ("Week of", monday.formatted(.dateTime.day().month(.wide)))
        }
        let weekday = date.formatted(.dateTime.weekday(.wide))
        return (day == store.today ? "Today · \(weekday)" : weekday, date.formatted(.dateTime.day().month(.wide)))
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
