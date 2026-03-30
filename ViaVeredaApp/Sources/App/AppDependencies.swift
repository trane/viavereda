import AVFoundation
import Foundation
import SwiftData
import ViaVeredaCore

@MainActor
@Observable
public final class AppDependencies {
    // SwiftData
    public let modelContainer: ModelContainer

    // Repositories
    public let practiceRepository: PracticeRepository
    public let statsRepository: StatsRepository
    public let settingsRepository: SettingsRepository
    public let reviewHistoryRepository: ReviewHistoryRepository

    // Services
    public let cardSelector: CardSelector
    public let sessionCoordinator: SessionCoordinator
    public let cardPresenter: CardPresenter
    public let progressTracker: ProgressTracker
    public let statsCalculator: StatsCalculator
    public let analyticsService: PracticeAnalyticsService
    public let speechService: SpeechSynthesisService

    // State
    public private(set) var currentLanguage: AppLanguage = .portuguese


    public init() throws {
        // Initialize SwiftData
        let schema = Schema([
            PracticeRecordEntity.self,
            CachedStatsEntity.self,
            UserSettingsEntity.self,
            PracticeStatEntity.self,
            ReviewHistoryEntryEntity.self
        ])
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false
        )
        self.modelContainer = try ModelContainer(
            for: schema,
            configurations: [modelConfiguration]
        )

        // Initialize repositories
        self.practiceRepository = SwiftDataPracticeRepository(modelContainer: modelContainer)
        self.statsRepository = SwiftDataStatsRepository(modelContainer: modelContainer)
        let settingsRepository = SwiftDataSettingsRepository(modelContainer: modelContainer)
        self.settingsRepository = settingsRepository
        self.reviewHistoryRepository = SwiftDataReviewHistoryRepository(modelContainer: modelContainer)

        // Initialize analytics service with background context
        let backgroundContext = ModelContext(modelContainer)
        backgroundContext.autosaveEnabled = false  // Manual control via persist()
        self.analyticsService = PracticeAnalyticsService(
            modelContext: backgroundContext,
            userId: "default"
        )

        // Initialize services
        self.cardPresenter = DefaultCardPresenter()
        self.progressTracker = DefaultProgressTracker()
        self.cardSelector = DefaultCardSelector()
        self.statsCalculator = DefaultStatsCalculator()
        self.speechService = AVSpeechSynthesisService()
        self.sessionCoordinator = DefaultSessionCoordinator(
            cardPresenter: cardPresenter,
            progressTracker: progressTracker,
            analyticsService: analyticsService,
            reviewHistoryRepository: reviewHistoryRepository
        )

        // Load initial language and start preloading app data
        // Note: Since this is an init, we can't easily await here if we want to be synchronous.
        // But we can trigger a task to load it.
        Task {
            // Start preloading app data immediately (before first screen renders)
            async let preloadTask: () = AppDataCache.shared.preload()

            // Load settings in parallel
            if let settings = try? await settingsRepository.getSettings() {
                self.currentLanguage = settings.language
            }

            // Ensure preload completes (though it continues in background regardless)
            await preloadTask
        }
    }

    public func updateLanguage(_ language: AppLanguage) {
        self.currentLanguage = language
    }

    // Factory methods for ViewModels
    public func makeHomeViewModel() -> HomeViewModel {
        HomeViewModel(
            cardSelector: cardSelector,
            practiceRepository: practiceRepository,
            statsRepository: statsRepository,
            settingsRepository: settingsRepository
        )
    }

    public func makePracticeSessionViewModel() -> PracticeSessionViewModel {
        PracticeSessionViewModel(
            sessionCoordinator: sessionCoordinator,
            cardPresenter: cardPresenter,
            progressTracker: progressTracker,
            practiceRepository: practiceRepository,
            statsRepository: statsRepository,
            statsCalculator: statsCalculator
        )
    }

    public func makeStatsViewModel() -> StatsViewModel {
        StatsViewModel(
            statsRepository: statsRepository,
            reviewHistoryRepository: reviewHistoryRepository
        )
    }

    public func makeSettingsViewModel() -> SettingsViewModel {
        SettingsViewModel(
            settingsRepository: settingsRepository,
            appDependencies: self
        )
    }

    public func makeVocabPracticeSessionViewModel() -> VocabPracticeSessionViewModel {
        VocabPracticeSessionViewModel(
            sessionCoordinator: DefaultVocabSessionCoordinator(),
            answerValidator: DefaultVocabAnswerValidator(),
            practiceRepository: practiceRepository,
            statsRepository: statsRepository,
            statsCalculator: statsCalculator,
            speechService: speechService
        )
    }

    /// Ensures app data is preloaded. Called from app's .task modifier.
    @MainActor
    func loadData() async {
        // Ensure cache preload completes before home screen tries to use it
        await AppDataCache.shared.preload()
    }
}
