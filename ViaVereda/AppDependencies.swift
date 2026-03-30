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

    // Services
    public let cardSelector: CardSelector
    public let sessionCoordinator: SessionCoordinator
    public let cardPresenter: CardPresenter
    public let progressTracker: ProgressTracker
    public let statsCalculator: StatsCalculator

    // State
    public private(set) var currentLanguage: AppLanguage = .portuguese


    public init() throws {
        // Initialize SwiftData
        let schema = Schema([
            PracticeRecordEntity.self,
            CachedStatsEntity.self,
            UserSettingsEntity.self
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

        // Initialize services
        self.cardPresenter = DefaultCardPresenter()
        self.progressTracker = DefaultProgressTracker()
        self.cardSelector = DefaultCardSelector()
        self.statsCalculator = DefaultStatsCalculator()
        self.sessionCoordinator = DefaultSessionCoordinator(
            cardPresenter: cardPresenter,
            progressTracker: progressTracker
        )

        // Load initial language
        // Note: Since this is an init, we can't easily await here if we want to be synchronous.
        // But we can trigger a task to load it.
        Task {
            if let settings = try? await settingsRepository.getSettings() {
                self.currentLanguage = settings.language
            }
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
            statsRepository: statsRepository
        )
    }

    public func makeSettingsViewModel() -> SettingsViewModel {
        SettingsViewModel(
            settingsRepository: settingsRepository,
            appDependencies: self
        )
    }

    // Backward compatibility - deprecated
    @MainActor
    func loadData() async {
        // This method is kept for backward compatibility but is no longer needed
        // ViewModels now load their own data
    }
}
