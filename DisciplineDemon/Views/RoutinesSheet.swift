import DisciplineCore
import DisciplineStore
import SwiftUI

/// Your routines: add, edit, and remove them in one calm panel.
struct RoutinesSheet: View {
    @Environment(PlannerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// The day on screen, so a new routine shows up there right away.
    let day: DayKey
    @State private var editing: Routine?
    @State private var isAdding = false
    @State private var toDelete: Routine?

    var body: some View {
        let routines = store.routines()
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Your routines").font(Theme.rounded(22, .semibold)).foregroundStyle(Theme.ink)
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(SoftButtonStyle())
                    .keyboardShortcut(.cancelAction)
            }
            Text("Things you do every day or every week. Fixed ones appear on your day by themselves; the rest wait in “To place” until you drag them to a time.")
                .font(Theme.rounded(12))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)

            if isAdding || editing != nil {
                RoutineForm(routine: editing, day: day) {
                    isAdding = false
                    editing = nil
                }
                .id(editing?.id)
            } else {
                Button { isAdding = true } label: { Label("New routine", systemImage: "plus") }
                    .buttonStyle(SoftButtonStyle(isOn: true))
            }

            ScrollView {
                VStack(spacing: 8) {
                    if routines.isEmpty && !isAdding {
                        Text("No routines yet.")
                            .font(Theme.rounded(13))
                            .foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(routines) { r in
                        row(r)
                    }
                }
            }
            .scrollIndicators(.never)
        }
        .padding(24)
        .frame(width: 460, height: 560)
        .background(Theme.paper)
        .preferredColorScheme(.light)
        .onAppear { if routines.isEmpty { isAdding = true } }
        .confirmationDialog("Delete \(toDelete?.title ?? "this routine")?", isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } })) {
            Button("Delete", role: .destructive) {
                if let r = toDelete {
                    if editing?.id == r.id { editing = nil }
                    store.deleteRoutine(r)
                }
                toDelete = nil
            }
        } message: {
            Text("It won't appear from today on. Days you already ticked keep it.")
        }
    }

    private func row(_ r: Routine) -> some View {
        let tint = Theme.tint(for: r.kind)
        return HStack(spacing: 10) {
            Circle().fill(tint.ink).frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 1) {
                Text(r.title).font(Theme.rounded(13, .medium)).foregroundStyle(r.isActive ? Theme.ink : Theme.muted)
                Text(RoutineForm.summary(r)).font(Theme.rounded(11)).foregroundStyle(Theme.muted)
            }
            Spacer()
            Button { isAdding = false; editing = r } label: { Image(systemName: "pencil") }
                .buttonStyle(SoftIconButtonStyle())
                .help("Edit")
            Button { toDelete = r } label: { Image(systemName: "trash") }
                .buttonStyle(SoftIconButtonStyle())
                .help("Delete")
        }
        .padding(10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner).strokeBorder(editing?.id == r.id ? Theme.accent.opacity(0.6) : Theme.line))
    }
}

/// Name, how often, time, and length of one routine.
private struct RoutineForm: View {
    @Environment(PlannerStore.self) private var store
    let routine: Routine?
    let day: DayKey
    let onClose: () -> Void

    @State private var title = ""
    @State private var kind: RoutineKind = .fixedDaily
    @State private var time = Date()
    @State private var duration = 30
    @FocusState private var nameFocused: Bool

    private static let durations = [5, 10, 15, 20, 30, 45, 60, 90, 120, 180]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField("Name, like “Skincare” or “Laundry”", text: $title)
                .textFieldStyle(.plain)
                .font(Theme.rounded(14))
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(Theme.paper, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line))
                .focused($nameFocused)

            VStack(alignment: .leading, spacing: 6) {
                label("How often")
                HStack(spacing: 6) {
                    choice("Every day, set time", .fixedDaily)
                    choice("Every day, any time", .flexibleDaily)
                    choice("Once a week", .weekly)
                }
            }

            HStack(spacing: 20) {
                if kind == .fixedDaily {
                    VStack(alignment: .leading, spacing: 6) {
                        label("At")
                        DatePicker("At", selection: $time, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .datePickerStyle(.field)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    label("Takes")
                    Picker("Takes", selection: $duration) {
                        ForEach(Self.durations, id: \.self) { Text(Self.minutes($0)).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                Spacer()
            }

            if routine != nil {
                Text("Changes start tomorrow (next week for weekly ones). Today stays as it is.")
                    .font(Theme.rounded(11))
                    .foregroundStyle(Theme.muted)
            }

            HStack {
                Spacer()
                Button("Cancel", action: onClose).buttonStyle(SoftButtonStyle())
                Button(routine == nil ? "Add routine" : "Save", action: save)
                    .buttonStyle(SoftButtonStyle(isOn: true))
                    .keyboardShortcut(.defaultAction)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line))
        .onAppear(perform: load)
    }

    private func label(_ text: String) -> some View {
        Text(text.uppercased()).font(Theme.rounded(10, .semibold)).kerning(0.6).foregroundStyle(Theme.muted)
    }

    private func choice(_ text: String, _ value: RoutineKind) -> some View {
        let tint = Theme.tint(for: value)
        let on = kind == value
        return Button { kind = value } label: {
            Text(text)
                .font(Theme.rounded(12, on ? .semibold : .regular))
                .foregroundStyle(on ? tint.ink : Theme.ink)
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(on ? tint.fill : Theme.paper, in: Capsule())
                .overlay(Capsule().strokeBorder(on ? tint.ink.opacity(0.5) : Theme.line))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func load() {
        if let r = routine {
            title = r.title
            kind = r.kind
            duration = r.durationMinutes
            time = store.date(day: store.today, minuteOfDay: r.defaultMinuteOfDay ?? 9 * 60)
        } else {
            time = store.date(day: store.today, minuteOfDay: 9 * 60)
            nameFocused = true
        }
    }

    private func save() {
        let c = store.calendar.dateComponents([.hour, .minute], from: time)
        let minute = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        if let r = routine {
            store.updateRoutine(r, title: title, kind: kind, defaultMinuteOfDay: minute, durationMinutes: duration, isActive: true)
        } else {
            store.addRoutine(title: title, kind: kind, defaultMinuteOfDay: minute, durationMinutes: duration)
            store.materialize(day: day)
        }
        onClose()
    }

    static func minutes(_ m: Int) -> String {
        if m < 60 { return "\(m) min" }
        return m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min"
    }

    static func summary(_ r: Routine) -> String {
        let length = minutes(r.durationMinutes)
        switch r.kind {
        case .fixedDaily:
            let m = r.defaultMinuteOfDay ?? 0
            return String(format: "Every day at %02d:%02d · ", m / 60, m % 60) + length
        case .flexibleDaily: return "Every day, any time · " + length
        case .weekly: return "Once a week · " + length
        }
    }
}
