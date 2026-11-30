import SwiftUI
import SwiftData

@main
struct WhenTogetherApp: App {
    @State private var model = AppModel()
    @State private var store = ProStore()
    @State private var catalog = CityCatalogStore()
    private let container = Persistence.makeContainer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(store)
                .environment(catalog)
        }
        .modelContainer(container)
    }
}
