import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem { Label("General", systemImage: "gearshape") }
            CalendarsSettingsView()
                .tabItem { Label("Calendars", systemImage: "calendar") }
        }
        .frame(width: 560, height: 480)
        .preferredColorScheme(.light)
    }
}
