import SwiftUI
import ViaVeredaCore

@Observable
@MainActor
public final class HomeViewModel {
    private let cardSelector: CardSelector
    private let practiceRepository: PracticeRepository
    private let statsRepository: StatsRepository
    private let settingsRepository: SettingsRepository

    private(set) var currentStreak: Int = 0
    private(set) var conjugationMastery: Double = 0.0
    private(set) var vocabularyMastery: Double = 0.0
    private(set) var conjugationDueCount: Int = 0
    private(set) var vocabularyDueCount: Int = 0
    private(set) var conjugationEnabled: Bool = true
    private(set) var vocabularyEnabled: Bool = true

    /// The current session type recommendation from SessionTypeSelector
    private var sessionRecommendation: SessionTypeRecommendation?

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
            let vocabCards = await AppDataCache.shared.getVocabCards()
            let presets = await AppDataCache.shared.getPresets()
            let cacheTime = (CFAbsoluteTimeGetCurrent() - cacheStart) * 1000
            print("⏱️ [HomeViewModel] Cache access: \(String(format: "%.2f", cacheTime))ms (\(allCards.count) conj, \(vocabCards.count) vocab, \(presets.count) presets)")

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

            // 5. Card selection for conjugation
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

            // 6. Session type recommendation
            let recommendStart = CFAbsoluteTimeGetCurrent()
            let selector = SessionTypeSelector(
                conjugationCards: allCards,
                vocabCards: vocabCards,
                records: recordsDict,
                settings: settings
            )
            self.sessionRecommendation = selector.recommend()
            self.conjugationDueCount = self.sessionRecommendation?.conjugationDueCount ?? 0
            self.vocabularyDueCount = self.sessionRecommendation?.vocabularyDueCount ?? 0
            self.conjugationMastery = stats?.conjugationMastery ?? 0.0
            self.vocabularyMastery = stats?.vocabMastery ?? 0.0
            self.conjugationEnabled = settings.conjugationPracticeEnabled
            self.vocabularyEnabled = settings.vocabularyPracticeEnabled
            let recommendTime = (CFAbsoluteTimeGetCurrent() - recommendStart) * 1000
            print("⏱️ [HomeViewModel] Session recommendation: \(String(format: "%.2f", recommendTime))ms (conj: \(sessionRecommendation?.conjugationDueCount ?? 0), vocab: \(sessionRecommendation?.vocabularyDueCount ?? 0))")

            // Get current streak
            self.currentStreak = stats?.currentStreak ?? 0

            let totalTime = (CFAbsoluteTimeGetCurrent() - totalStart) * 1000
            print("⏱️ ═══════════════════════════════════════════════════════════")
            print("⏱️ [HomeViewModel] loadData() TOTAL: \(String(format: "%.2f", totalTime))ms")
            print("⏱️   Cache:       \(String(format: "%7.2f", cacheTime))ms")
            print("⏱️   Records:     \(String(format: "%7.2f", recordsTime))ms")
            print("⏱️   Settings:    \(String(format: "%7.2f", settingsTime))ms")
            print("⏱️   Dict:        \(String(format: "%7.2f", dictTime))ms")
            print("⏱️   Selection:   \(String(format: "%7.2f", selectionTime))ms")
            print("⏱️   Recommend:   \(String(format: "%7.2f", recommendTime))ms")
            print("⏱️ ═══════════════════════════════════════════════════════════")
        } catch {
            print("Error loading data: \(error)")
        }
    }

    func getSessionCards(for type: SessionType) async -> [AnyCard] {
        do {
            // Get cached data (preloaded at app launch)
            let allCards = await AppDataCache.shared.getCards()
            let vocabCards = await AppDataCache.shared.getVocabCards()
            let presets = await AppDataCache.shared.getPresets()

            let practiceRecords = try await practiceRepository.getAllRecords()
            let settings = try await settingsRepository.getSettings()

            let recordsDict = Dictionary(uniqueKeysWithValues: practiceRecords.map { ($0.cardId, $0) })
            let selectedPreset = settings.selectedPresetId.flatMap { presetId in
                presets.first { $0.id == presetId }
            }

            // Select cards based on session type
            switch type {
            case .conjugation:
                let conjugationCards = cardSelector.selectCardsForSession(
                    allCards: allCards,
                    practiceRecords: recordsDict,
                    settings: settings,
                    preset: selectedPreset,
                    maxCards: settings.cardsPerSession
                )
                return conjugationCards.map { AnyCard.conjugation($0) }

            case .vocabulary:
                let vocabSelector = VocabCardSelector(
                    cards: vocabCards,
                    records: recordsDict
                )
                // Use settings-derived CEFR levels
                let selectedVocabCards = vocabSelector.selectForSession(
                    levels: settings.vocabMaxCEFRLevel.allLevelsUpToSelf,
                    maxCards: settings.cardsPerSession,
                    maxNewCards: settings.cardsPerSession / 2
                )
                return selectedVocabCards.map { AnyCard.vocabulary($0) }
            }
        } catch {
            print("Error getting session cards: \(error)")
            return []
        }
    }
}
