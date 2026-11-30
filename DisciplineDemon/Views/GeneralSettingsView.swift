import SwiftUI

struct GeneralSettingsView: View {
    @State private var openAtLogin = LoginItem.isEnabled
    @State private var error: String?

    var body: some View {
        Form {
            Toggle("Open Discipline Demon at login", isOn: $openAtLogin)
                .onChange(of: openAtLogin) { _, on in
                    do { try LoginItem.set(on); error = nil } catch { self.error = "macOS didn't allow that. Check System Settings → General → Login Items." }
                }
            if let error { Text(error).font(.caption).foregroundStyle(.orange) }
            Text("Your plans are saved on this Mac in ~/Library/Application Support/Discipline Demon.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
    }
}
