import DisciplineStore
import SwiftUI

/// Add, color, switch off, and remove read-only Google (iCal) calendars.
struct CalendarsSettingsView: View {
    @Environment(CalendarSync.self) private var sync
    @State private var name = ""
    @State private var url = ""
    @State private var color = Color(hex: "#4A90E2")

    var body: some View {
        Form {
            Section("Your calendars") {
                let sources = sync.sources()
                if sources.isEmpty {
                    Text("No calendars yet.").foregroundStyle(.secondary)
                }
                ForEach(sources) { s in
                    row(s)
                }
            }
            Section("Add a calendar") {
                TextField("Name", text: $name, prompt: Text("School"))
                TextField("iCal address", text: $url, prompt: Text("https://calendar.google.com/calendar/ical/…/basic.ics"))
                ColorPicker("Color", selection: $color, supportsOpacity: false)
                Text("In Google Calendar on the web: Settings → click your calendar → Integrate calendar → copy \u{201C}Secret address in iCal format\u{201D}. Keep it private, since anyone with the link can see that calendar.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Add Calendar") {
                    let s = sync.add(name: name, url: url, colorHex: color.hexString)
                    name = ""
                    url = ""
                    Task { await sync.refresh(s) }
                }
                .disabled(CalendarSync.normalizedURL(url) == nil)
            }
        }
        .formStyle(.grouped)
    }

    private func row(_ s: CalendarSource) -> some View {
        HStack(alignment: .firstTextBaseline) {
            ColorPicker("", selection: Binding(get: { Color(hex: s.colorHex) }, set: { s.colorHex = $0.hexString; sync.changed() }), supportsOpacity: false)
                .labelsHidden()
            VStack(alignment: .leading, spacing: 2) {
                Text(s.name)
                if let error = s.lastError {
                    Text(error).font(.caption).foregroundStyle(.orange)
                } else if let when = s.lastFetchedAt {
                    Text("Updated \(when.formatted(.relative(presentation: .named)))").font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("Not loaded yet").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Toggle("Show", isOn: Binding(get: { s.isEnabled }, set: { s.isEnabled = $0; sync.changed() }))
                .labelsHidden()
            Button(role: .destructive) { sync.remove(s) } label: { Image(systemName: "trash") }
                .buttonStyle(.borderless)
                .help("Remove this calendar")
        }
    }
}
