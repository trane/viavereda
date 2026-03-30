import SwiftUI
import SwiftData

@main
struct ViaVeredaApp: App {
    @State private var dependencies: AppDependencies

    init() {
        do {
            _dependencies = State(initialValue: try AppDependencies())
        } catch {
            fatalError("Failed to initialize AppDependencies: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(dependencies)
                .theme(BrazilianTheme())
                .task {
                    await dependencies.loadData()
                }
        }
        .modelContainer(dependencies.modelContainer)
    }
}
