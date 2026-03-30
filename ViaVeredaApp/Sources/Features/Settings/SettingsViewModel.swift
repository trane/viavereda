import Foundation
import SwiftUI
import ViaVeredaCore

@Observable
@MainActor
public final class SettingsViewModel {
    private let settingsRepository: SettingsRepository
    private let appDependencies: AppDependencies?
    private let knowledgeScoreCalculator = KnowledgeScoreCalculator()

    private var allCards: [ConjugationCard] = []
    private var practiceRecords: [String: PracticeRecord] = [:]

    private(set) var presets: [Preset] = []
    private(set) var selectedPresetId: String?
    private(set) var cardsPerSession: Int = 10
    private(set) var language: AppLanguage = .portuguese
    private(set) var knowledgeScore: Double = 0.0
    private(set) var conjugationPracticeEnabled: Bool = true
    private(set) var vocabularyPracticeEnabled: Bool = true
    private(set) var vocabCEFRLevel: CEFRLevel = .b1

    public init(settingsRepository: SettingsRepository, appDependencies: AppDependencies? = nil) {
        self.settingsRepository = settingsRepository
        self.appDependencies = appDependencies
    }

    func loadSettings() async {
        knowledgeScore = 0.0

        await loadUserSettings()
        await loadAppContent()
        await loadPracticeRecords()
        recalculateKnowledgeScore()
    }

    func updateCardsPerSession(_ count: Int) {
        cardsPerSession = count
        Task {
            await saveSettings()
        }
    }

    func updateLanguage(_ language: AppLanguage) {
        self.language = language
        Task {
            appDependencies?.updateLanguage(language)
            await saveSettings()
        }
    }

    func updateSelectedPreset(_ presetId: String?) {
        selectedPresetId = presetId
        recalculateKnowledgeScore()

        Task {
            await saveSettings()
        }
    }

    func updateConjugationPracticeEnabled(_ enabled: Bool) {
        conjugationPracticeEnabled = enabled
        Task {
            await saveSettings()
        }
    }

    func updateVocabularyPracticeEnabled(_ enabled: Bool) {
        vocabularyPracticeEnabled = enabled
        Task {
            await saveSettings()
        }
    }

    func updateVocabCEFRLevel(_ level: CEFRLevel) {
        vocabCEFRLevel = level
        Task {
            await saveSettings()
        }
    }

    private func saveSettings() async {
        do {
            var settings = try await settingsRepository.getSettings()
            settings.selectedPresetId = selectedPresetId
            settings.cardsPerSession = cardsPerSession
            settings.language = language
            settings.conjugationPracticeEnabled = conjugationPracticeEnabled
            settings.vocabularyPracticeEnabled = vocabularyPracticeEnabled
            settings.vocabMaxCEFRLevel = vocabCEFRLevel
            try await settingsRepository.saveSettings(settings)
        } catch {
            print("Error saving settings: \(error)")
        }
    }

    private func loadUserSettings() async {
        do {
            let settings = try await settingsRepository.getSettings()
            selectedPresetId = settings.selectedPresetId
            cardsPerSession = settings.cardsPerSession
            language = settings.language
            conjugationPracticeEnabled = settings.conjugationPracticeEnabled
            vocabularyPracticeEnabled = settings.vocabularyPracticeEnabled
            vocabCEFRLevel = settings.vocabMaxCEFRLevel
        } catch {
            print("Error loading settings: \(error)")
            selectedPresetId = nil
            cardsPerSession = 10
            language = .portuguese
            conjugationPracticeEnabled = true
            vocabularyPracticeEnabled = true
            vocabCEFRLevel = .b1
        }
    }

    private func loadAppContent() async {
        // Use cached data loaded at app launch via async actor
        allCards = await AppDataCache.shared.getCards()
        presets = await AppDataCache.shared.getPresets()
    }

    private func loadPracticeRecords() async {
        guard let practiceRepository = appDependencies?.practiceRepository else {
            practiceRecords = [:]
            return
        }

        do {
            let records = try await practiceRepository.getAllRecords()
            practiceRecords = Dictionary(uniqueKeysWithValues: records.map { ($0.cardId, $0) })
        } catch {
            print("Error loading practice records: \(error)")
            practiceRecords = [:]
        }
    }

    private func recalculateKnowledgeScore() {
        guard
            let presetId = selectedPresetId,
            let preset = presets.first(where: { $0.id == presetId })
        else {
            knowledgeScore = 0.0
            return
        }

        knowledgeScore = knowledgeScoreCalculator.score(
            for: preset,
            cards: allCards,
            practiceRecords: practiceRecords
        )
    }
}
