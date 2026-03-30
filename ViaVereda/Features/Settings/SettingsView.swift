import SwiftUI
import ViaVeredaCore

struct SettingsView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.theme) var theme
    @State private var viewModel: SettingsViewModel?

    var body: some View {
        NavigationStack {
            List {
                // CEFR Level selection
                Section {
                    ForEach(CEFRLevel.allCases, id: \.self) { level in
                        Button {
                            viewModel?.toggleLevel(level)
                        } label: {
                            HStack {
                                Text(level.displayName)
                                    .foregroundStyle(theme.text)
                                Spacer()
                                if viewModel?.selectedLevels.contains(level) == true {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(theme.primary)
                                }
                            }
                        }
                        .accessibilityIdentifier("level_\(level.rawValue)")
                    }
                } header: {
                    Text("settings.levels")
                }
            }
            .navigationTitle("settings.title")
        }
        .task {
            if viewModel == nil {
                viewModel = dependencies.makeSettingsViewModel()
            }
            await viewModel?.loadSettings()
        }
    }
}

#Preview {
    SettingsView()
}
