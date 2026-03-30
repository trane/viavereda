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
    private(set) var mastery: Double = 0.0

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
        let totalStart = CFAbsoluteTimeGetCurrent()
        print("⏱️ ═══════════════════════════════════════════════════════════")
        print("⏱️ [HomeViewModel] loadData() STARTED")
        print("⏱️ ═══════════════════════════════════════════════════════════")

        do {
            // 1. Get cached data (preloaded at app launch)
            let cacheStart = CFAbsoluteTimeGetCurrent()
            let allCards = await AppDataCache.shared.getCards()
            let presets = await AppDataCache.shared.getPresets()
            let cacheTime = (CFAbsoluteTimeGetCurrent() - cacheStart) * 1000
            print("⏱️ [HomeViewModel] Cache access: \(String(format: "%.2f", cacheTime))ms (\(allCards.count) cards, \(presets.count) presets)")

            // 2. Fetch practice records from SwiftData
            let recordsStart = CFAbsoluteTimeGetCurrent()
            let practiceRecords = try await practiceRepository.getAllRecords()
            let recordsTime = (CFAbsoluteTimeGetCurrent() - recordsStart) * 1000
            print("⏱️ [HomeViewModel] Practice records: \(String(format: "%.2f", recordsTime))ms (\(practiceRecords.count) records)")

            // 3. Fetch settings and stats
            let settingsStart = CFAbsoluteTimeGetCurrent()
            let settings = try await settingsRepository.getSettings()
            let stats = try await statsRepository.getStats()
            let settingsTime = (CFAbsoluteTimeGetCurrent() - settingsStart) * 1000
            print("⏱️ [HomeViewModel] Settings/stats: \(String(format: "%.2f", settingsTime))ms")

            // 4. Convert to dictionary
            let dictStart = CFAbsoluteTimeGetCurrent()
            let recordsDict = Dictionary(uniqueKeysWithValues: practiceRecords.map { ($0.cardId, $0) })
            let selectedPreset = settings.selectedPresetId.flatMap { presetId in
                presets.first { $0.id == presetId }
            }
            let dictTime = (CFAbsoluteTimeGetCurrent() - dictStart) * 1000
            print("⏱️ [HomeViewModel] Dict conversion: \(String(format: "%.2f", dictTime))ms")

            // 5. Card selection
            let selectionStart = CFAbsoluteTimeGetCurrent()
            let sessionCards = cardSelector.selectCardsForSession(
                allCards: allCards,
                practiceRecords: recordsDict,
                settings: settings,
                preset: selectedPreset,
                maxCards: settings.cardsPerSession
            )
            let selectionTime = (CFAbsoluteTimeGetCurrent() - selectionStart) * 1000
            print("⏱️ [HomeViewModel] Card selection: \(String(format: "%.2f", selectionTime))ms")

            self.dueCardCount = sessionCards.count

            // Get current streak and mastery
            self.currentStreak = stats?.currentStreak ?? 0
            self.mastery = stats?.overallMastery ?? 0.0

            let totalTime = (CFAbsoluteTimeGetCurrent() - totalStart) * 1000
            print("⏱️ ═══════════════════════════════════════════════════════════")
            print("⏱️ [HomeViewModel] loadData() TOTAL: \(String(format: "%.2f", totalTime))ms")
            print("⏱️   Cache:     \(String(format: "%7.2f", cacheTime))ms")
            print("⏱️   Records:   \(String(format: "%7.2f", recordsTime))ms")
            print("⏱️   Settings:  \(String(format: "%7.2f", settingsTime))ms")
            print("⏱️   Dict:      \(String(format: "%7.2f", dictTime))ms")
            print("⏱️   Selection: \(String(format: "%7.2f", selectionTime))ms")
            print("⏱️ ═══════════════════════════════════════════════════════════")
        } catch {
            print("Error loading data: \(error)")
        }
    }

    func getSessionCards() async -> [ConjugationCard] {
        do {
            // Get cached data (preloaded at app launch)
            let allCards = await AppDataCache.shared.getCards()
            let presets = await AppDataCache.shared.getPresets()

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
