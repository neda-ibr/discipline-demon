import DisciplineStore
import SwiftData
import SwiftUI

@main
struct DisciplineDemonApp: App {
    private let model = AppModel.shared

    var body: some Scene {
        WindowGroup {
            Text("Discipline Demon")
                .frame(minWidth: 400, minHeight: 300)
                .environment(model.store)
        }
        .modelContainer(model.container)
    }
}
