import SwiftUI
import ViaVeredaCore

@Observable
@MainActor
public final class HomeViewModel {
    private let cardSelector: CardSelector
    private let practiceRepository: PracticeRepository
    private let statsRepository: StatsRepository
    private let settingsRepository: SettingsRepository

    private(set) var dueCardCount: Int = 0
    private(set) var currentStreak: Int = 0

    public init(
        cardSelector: CardSelector,
        practiceRepository: PracticeRepository,
        statsRepository: StatsRepository,
        settingsRepository: SettingsRepository
    ) {
        self.cardSelector = cardSelector
        self.practiceRepository = practiceRepository
        self.statsRepository = statsRepository
        self.settingsRepository = settingsRepository
    }

    func loadData() async {
        do {
            // Load all data from app-data.json v2.0 format
            guard let url = Bundle.main.url(forResource: "app-data", withExtension: "json") else {
                print("Error: app-data.json not found in bundle")
                return
            }
            let data = try Data(contentsOf: url)
            print("📦 Loaded app-data.json: \(data.count) bytes")
            let allCards = try CardLoader.loadConjugationCardsFromAppData(from: data)
            let presets = try CardLoader.loadPresetsFromAppData(from: data)
            print("✅ Parsed \(allCards.count) cards from app-data.json")
            let practiceRecords = try await practiceRepository.getAllRecords()
            let settings = try await settingsRepository.getSettings()
            let stats = try await statsRepository.getStats()

            // Convert to dictionary
            let recordsDict = Dictionary(uniqueKeysWithValues: practiceRecords.map { ($0.cardId, $0) })
            let selectedPreset = settings.selectedPresetId.flatMap { presetId in
                presets.first { $0.id == presetId }
            }

            // Calculate due count
            let sessionCards = cardSelector.selectCardsForSession(
                allCards: allCards,
                practiceRecords: recordsDict,
                settings: settings,
                preset: selectedPreset,
                maxCards: settings.cardsPerSession
            )
            print("🎯 CardSelector returned \(sessionCards.count) session cards")
            self.dueCardCount = sessionCards.count

            // Get current streak
            self.currentStreak = stats?.currentStreak ?? 0
        } catch {
            print("Error loading data: \(error)")
        }
    }

    func getSessionCards() async -> [ConjugationCard] {
        do {
            guard let url = Bundle.main.url(forResource: "app-data", withExtension: "json") else {
                print("Error: app-data.json not found in bundle")
                return []
            }
            let data = try Data(contentsOf: url)
            let allCards = try CardLoader.loadConjugationCardsFromAppData(from: data)
            let presets = try CardLoader.loadPresetsFromAppData(from: data)
            let practiceRecords = try await practiceRepository.getAllRecords()
            let settings = try await settingsRepository.getSettings()

            let recordsDict = Dictionary(uniqueKeysWithValues: practiceRecords.map { ($0.cardId, $0) })
            let selectedPreset = settings.selectedPresetId.flatMap { presetId in
                presets.first { $0.id == presetId }
            }

            return cardSelector.selectCardsForSession(
                allCards: allCards,
                practiceRecords: recordsDict,
                settings: settings,
                preset: selectedPreset,
                maxCards: settings.cardsPerSession
            )
        } catch {
            print("Error getting session cards: \(error)")
            return []
        }
    }
}
