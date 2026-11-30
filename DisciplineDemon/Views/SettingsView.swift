import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            CalendarsSettingsView()
                .tabItem { Label("Calendars", systemImage: "calendar") }
        }
        .frame(width: 560, height: 480)
    }
}
