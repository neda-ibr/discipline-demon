import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem { Label("General", systemImage: "gearshape") }
            RoutinesSettingsView()
                .tabItem { Label("Routines", systemImage: "repeat") }
            CalendarsSettingsView()
                .tabItem { Label("Calendars", systemImage: "calendar") }
        }
        .frame(width: 560, height: 480)
    }
}
