import XCTest
@testable import ViaVeredaCore
@testable import ViaVeredaApp

/// Unit tests for StatsViewModel calendar heat map logic
@MainActor
final class StatsViewModelTests: XCTestCase {

    // MARK: - Calendar Data Calculation Tests

    func testCalendarDataCoversLast90Days() async throws {
        // Given: A mock stats repository and review history repository
        let mockStatsRepo = MockStatsRepository()
        let mockReviewRepo = MockReviewHistoryRepository()

        // Create some review entries over the past 90 days
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // Add entries for days -89, -45, -30, -10, -1 (relative to today)
        for dayOffset in [-89, -45, -30, -10, -1] {
            if let date = calendar.date(byAdding: .day, value: dayOffset, to: today) {
                let entry = ReviewHistoryEntry(
                    timestamp: date,
                    cardId: "test-card",
                    personKey: "eu",
                    wasCorrect: true
                )
                try await mockReviewRepo.save(entry: entry)
            }
        }

        // When: We load stats
        let viewModel = StatsViewModel(
            statsRepository: mockStatsRepo,
            reviewHistoryRepository: mockReviewRepo
        )
        await viewModel.loadStats()

        // Then: Calendar data should have 90 entries
        XCTAssertEqual(viewModel.calendarData.count, 90, "Calendar data should cover 90 days")
    }

    func testCalendarDataCountsReviewsPerDay() async throws {
        // Given: A mock repository with multiple reviews on the same day
        let mockStatsRepo = MockStatsRepository()
        let mockReviewRepo = MockReviewHistoryRepository()

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // Add 5 reviews on the same day
        for i in 0..<5 {
            let entry = ReviewHistoryEntry(
                id: "entry-\(i)",
                timestamp: today,
                cardId: "test-card-\(i)",
                personKey: "eu",
                wasCorrect: true
            )
            try await mockReviewRepo.save(entry: entry)
        }

        // When: We load stats
        let viewModel = StatsViewModel(
            statsRepository: mockStatsRepo,
            reviewHistoryRepository: mockReviewRepo
        )
        await viewModel.loadStats()

        // Then: Today should have 5 reviews
        let todayData = viewModel.calendarData.last // Last entry should be today
        XCTAssertEqual(todayData?.count, 5, "Today should have 5 reviews")
    }

    func testCalendarDayIntensityCalculation() {
        // Given: CalendarDay instances with different counts
        let day0 = CalendarDay(date: Date(), count: 0)
        let day5 = CalendarDay(date: Date(), count: 5)
        let day10 = CalendarDay(date: Date(), count: 10)
        let day20 = CalendarDay(date: Date(), count: 20)
        let day50 = CalendarDay(date: Date(), count: 50)

        // Then: Intensity should be calculated correctly (max at 20)
        XCTAssertEqual(day0.intensity, 0.0, accuracy: 0.01)
        XCTAssertEqual(day5.intensity, 0.25, accuracy: 0.01)
        XCTAssertEqual(day10.intensity, 0.5, accuracy: 0.01)
        XCTAssertEqual(day20.intensity, 1.0, accuracy: 0.01)
        XCTAssertEqual(day50.intensity, 1.0, accuracy: 0.01, "Intensity should cap at 1.0")
    }

    func testTotalCardsCompleted() async throws {
        // Given: A repository with multiple reviews
        let mockStatsRepo = MockStatsRepository()
        let mockReviewRepo = MockReviewHistoryRepository()

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // Add 15 reviews over different days
        for i in 0..<15 {
            let dayOffset = -(i * 3) // Every 3 days
            if let date = calendar.date(byAdding: .day, value: dayOffset, to: today) {
                let entry = ReviewHistoryEntry(
                    id: "entry-\(i)",
                    timestamp: date,
                    cardId: "test-card-\(i)",
                    personKey: "eu",
                    wasCorrect: true
                )
                try await mockReviewRepo.save(entry: entry)
            }
        }

        // When: We load stats
        let viewModel = StatsViewModel(
            statsRepository: mockStatsRepo,
            reviewHistoryRepository: mockReviewRepo
        )
        await viewModel.loadStats()

        // Then: Total cards completed should be 15
        XCTAssertEqual(viewModel.totalCardsCompleted, 15)
    }

    func testAverageCardsPerDay() async throws {
        // Given: A repository with 30 reviews over 6 days
        let mockStatsRepo = MockStatsRepository()
        let mockReviewRepo = MockReviewHistoryRepository()

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // Add 5 reviews per day for 6 days
        for dayOffset in [0, -1, -2, -3, -4, -5] {
            for i in 0..<5 {
                if let date = calendar.date(byAdding: .day, value: dayOffset, to: today) {
                    let entry = ReviewHistoryEntry(
                        id: "entry-\(dayOffset)-\(i)",
                        timestamp: date,
                        cardId: "test-card",
                        personKey: "eu",
                        wasCorrect: true
                    )
                    try await mockReviewRepo.save(entry: entry)
                }
            }
        }

        // When: We load stats
        let viewModel = StatsViewModel(
            statsRepository: mockStatsRepo,
            reviewHistoryRepository: mockReviewRepo
        )
        await viewModel.loadStats()

        // Then: Average should be 5.0 cards per day
        XCTAssertEqual(viewModel.averageCardsPerDay, 5.0, accuracy: 0.01)
    }
}

// MARK: - Mock Repositories

/// @unchecked Sendable: Test mock only used in single-threaded @MainActor test context
final class MockStatsRepository: StatsRepository, @unchecked Sendable {
    var stats: CachedStats?

    func getStats() async throws -> CachedStats? {
        return stats ?? CachedStats(
            currentStreak: 0,
            lastPracticeDate: nil,
            overallMastery: 0.0,
            tenseMastery: [:],
            weakVerbIds: [],
            lastUpdated: Date()
        )
    }

    func saveStats(_ stats: CachedStats) async throws {
        self.stats = stats
    }
}

/// @unchecked Sendable: Test mock only used in single-threaded @MainActor test context
final class MockReviewHistoryRepository: ReviewHistoryRepository, @unchecked Sendable {
    private var entries: [ReviewHistoryEntry] = []

    func save(entry: ReviewHistoryEntry) async throws {
        entries.append(entry)
    }

    func fetchAll() async throws -> [ReviewHistoryEntry] {
        return entries.sorted { $0.timestamp > $1.timestamp }
    }

    func fetchForCard(cardId: String) async throws -> [ReviewHistoryEntry] {
        return entries.filter { $0.cardId == cardId }.sorted { $0.timestamp < $1.timestamp }
    }

    func fetchForDateRange(start: Date, end: Date) async throws -> [ReviewHistoryEntry] {
        return entries.filter { $0.timestamp >= start && $0.timestamp <= end }
            .sorted { $0.timestamp < $1.timestamp }
    }
}
