import SwiftUI
import SwiftData
import ViaVeredaCore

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
                .environment(\.locale, Locale(identifier: dependencies.currentLanguage.rawValue))
                .theme(BrazilianTheme())
                .task {
                    await dependencies.loadData()
                }
        }
        .modelContainer(dependencies.modelContainer)
    }
}
