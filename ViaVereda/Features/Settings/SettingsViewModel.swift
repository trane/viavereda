import SwiftUI
import ViaVeredaCore

@Observable
@MainActor
public final class SettingsViewModel {
    private let settingsRepository: SettingsRepository

    private(set) var selectedLevels: Set<CEFRLevel> = []

    public init(settingsRepository: SettingsRepository) {
        self.settingsRepository = settingsRepository
    }

    func loadSettings() async {
        do {
            let settings = try await settingsRepository.getSettings()
            selectedLevels = settings.selectedCEFRLevels
        } catch {
            print("Error loading settings: \(error)")
            selectedLevels = [.a1, .a2] // Default to A1, A2
        }
    }

    func toggleLevel(_ level: CEFRLevel) {
        if selectedLevels.contains(level) {
            selectedLevels.remove(level)
        } else {
            selectedLevels.insert(level)
        }

        // Ensure at least one level is selected
        if selectedLevels.isEmpty {
            selectedLevels.insert(level)
            return
        }

        Task {
            await saveSettings()
        }
    }

    private func saveSettings() async {
        do {
            var settings = try await settingsRepository.getSettings()
            settings.selectedCEFRLevels = selectedLevels
            try await settingsRepository.saveSettings(settings)
        } catch {
            print("Error saving settings: \(error)")
        }
    }
}
