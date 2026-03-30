import SwiftUI
import SwiftData
import ViaVeredaCore
import ViaVeredaUI
#if canImport(UIKit)
import UIKit
#endif

@main
struct ViaVeredaApp: App {
    @State private var dependencies: AppDependencies

    init() {
        do {
            _dependencies = State(initialValue: try AppDependencies())
        } catch {
            fatalError("Failed to initialize AppDependencies: \(error)")
        }

        #if os(iOS)
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundColor = .clear
        
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().compactAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
        #endif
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
