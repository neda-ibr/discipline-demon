import DisciplineCore
import DisciplineStore
import SwiftUI

/// Add, edit, reorder, and delete routines.
struct RoutinesSettingsView: View {
    @Environment(PlannerStore.self) private var store
    @State private var selection: Routine.ID?
    @State private var confirmDelete = false

    var body: some View {
        HSplitView {
            List(selection: $selection) {
                ForEach(store.routines()) { r in
                    HStack {
                        Text(r.title).foregroundStyle(r.isActive ? .primary : .secondary)
                        Spacer()
                        Text(label(r)).font(.caption).foregroundStyle(.secondary)
                    }
                    .tag(r.id)
                }
                .onMove { store.moveRoutines(from: $0, to: $1) }
            }
            .frame(minWidth: 200)
            .confirmationDialog("Delete this routine?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) {
                    if let r = store.routines().first(where: { $0.id == selection }) { store.deleteRoutine(r); selection = nil }
                }
            } message: {
                Text("It won't appear from today on. Past days keep it.")
            }
            .safeAreaInset(edge: .bottom) {
                HStack {
                    Button { selection = store.addRoutine(title: "New routine", kind: .flexibleDaily, defaultMinuteOfDay: nil, durationMinutes: 30)?.id } label: { Image(systemName: "plus") }
                    Button { confirmDelete = true } label: { Image(systemName: "minus") }
                    .disabled(selection == nil)
                    Spacer()
                }
                .buttonStyle(.borderless)
                .padding(6)
            }

            Group {
                if let r = store.routines().first(where: { $0.id == selection }) {
                    RoutineEditor(routine: r).id(r.id)
                } else {
                    Text("Select a routine").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(minWidth: 280)
        }
    }

    private func label(_ r: Routine) -> String {
        switch r.kind {
        case .fixedDaily:
            let m = r.defaultMinuteOfDay ?? 0
            return String(format: "daily %02d:%02d", m / 60, m % 60)
        case .flexibleDaily: return "daily, any time"
        case .weekly: return "weekly"
        }
    }
}

private struct RoutineEditor: View {
    @Environment(PlannerStore.self) private var store
    let routine: Routine
    @State private var title = ""
    @State private var kind: RoutineKind = .fixedDaily
    @State private var time = Date()
    @State private var duration = 30
    @State private var isActive = true

    var body: some View {
        Form {
            TextField("Name", text: $title)
            Picker("Repeats", selection: $kind) {
                Text("Every day, same time").tag(RoutineKind.fixedDaily)
                Text("Every day, time varies").tag(RoutineKind.flexibleDaily)
                Text("Once a week").tag(RoutineKind.weekly)
            }
            if kind == .fixedDaily {
                DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
            }
            Stepper("Takes \(duration) min", value: $duration, in: 5...600, step: 5)
            Toggle("Active", isOn: $isActive)
            Text("Changes apply from tomorrow (or next week). Today's schedule stays as it is.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("Save") { save() }
                .keyboardShortcut(.defaultAction)
        }
        .formStyle(.grouped)
        .onAppear(perform: load)
    }

    private func load() {
        title = routine.title
        kind = routine.kind
        duration = routine.durationMinutes
        isActive = routine.isActive
        let m = routine.defaultMinuteOfDay ?? 9 * 60
        time = store.date(day: store.today, minuteOfDay: m)
    }

    private func save() {
        let c = store.calendar.dateComponents([.hour, .minute], from: time)
        store.updateRoutine(routine, title: title, kind: kind, defaultMinuteOfDay: (c.hour ?? 0) * 60 + (c.minute ?? 0),
                            durationMinutes: duration, isActive: isActive)
    }
}
