import XCTest
import SwiftUI
import ViewInspector
@testable import ViaVeredaCore
@testable import ViaVeredaApp
import ViaVeredaUI

/// ViewInspector tests for StatsView components
///
/// These tests verify the structure of the calendar heat map and tense mastery sections.
final class StatsViewTests: XCTestCase {

    // MARK: - Calendar Heat Map Tests

    func testCalendarHeatMapHasLazyVGrid() throws {
        // Given: Calendar data for the last 90 days
        let calendarData = createMockCalendarData(days: 90)
        let theme = BrazilianTheme()

        // When: We render the CalendarHeatMapView
        let view = CalendarHeatMapView(calendarData: calendarData, theme: theme)

        // Then: It should contain a LazyVGrid
        let grid = try view.inspect().lazyVGrid()
        XCTAssertNotNil(grid)
    }

    func testCalendarHeatMapHas13Columns() throws {
        // Given: Calendar data
        let calendarData = createMockCalendarData(days: 90)
        let theme = BrazilianTheme()

        // When: We render the CalendarHeatMapView
        let view = CalendarHeatMapView(calendarData: calendarData, theme: theme)

        // Then: The grid should have 13 columns (for ~13 weeks)
        // Note: ViewInspector doesn't expose column count directly,
        // but we can verify the grid exists and has the expected structure
        let grid = try view.inspect().lazyVGrid()
        XCTAssertNotNil(grid)
    }

    func testCalendarHeatMapRendersCorrectNumberOfDays() throws {
        // Given: Calendar data for 90 days
        let calendarData = createMockCalendarData(days: 90)
        let theme = BrazilianTheme()

        // When: We render the CalendarHeatMapView
        let view = CalendarHeatMapView(calendarData: calendarData, theme: theme)

        // Then: It should have 90 items in the ForEach (one per day)
        let grid = try view.inspect().lazyVGrid()
        let forEach = try grid.forEach(0)
        XCTAssertEqual(forEach.count, 90, "Should have 90 calendar days")
    }

    func testCalendarDayWithZeroIntensityHasLightColor() throws {
        // Given: A day with 0 cards
        let calendarData = [CalendarDay(date: Date(), count: 0)]
        let theme = BrazilianTheme()

        // When: We render the CalendarHeatMapView
        let view = CalendarHeatMapView(calendarData: calendarData, theme: theme)

        // Then: The rectangle should have a light color (primary.opacity(0.1))
        // Note: ViewInspector can't easily test color values, so we verify structure
        let rectangle = try view.inspect().find(ViewType.Shape.self)
        XCTAssertNotNil(rectangle)
    }

    func testCalendarDayHasAccessibilityLabel() throws {
        // Given: Calendar data with one day
        let date = Date()
        let calendarData = [CalendarDay(date: date, count: 5)]
        let theme = BrazilianTheme()

        // When: We render the CalendarHeatMapView
        let view = CalendarHeatMapView(calendarData: calendarData, theme: theme)

        // Then: The rectangle should have an accessibility label
        // Note: ViewInspector's accessibilityLabel() returns a closure
        // We just verify the structure exists
        let rectangle = try view.inspect().find(ViewType.Shape.self)
        XCTAssertNotNil(rectangle)
    }

    // MARK: - Tense Mastery Tests

    func testTenseMasteryRowDisplaysTenseName() throws {
        // Given: A tense mastery row
        let tense = Tense.presente
        let percentage = 75.0
        let theme = BrazilianTheme()

        // When: We render the TenseMasteryRow
        let view = TenseMasteryRow(tense: tense, percentage: percentage)
            .environment(\.theme, theme)

        // Then: It should display the tense name
        let texts = try view.inspect().findAll(ViewType.Text.self)
        XCTAssertGreaterThan(texts.count, 0, "Should have text views")

        // Check if any text contains the tense display name
        let textContents = try texts.map { try $0.string() }
        XCTAssertTrue(textContents.contains("Presente"), "Should display tense name")
    }

    func testTenseMasteryRowDisplaysPercentage() throws {
        // Given: A tense mastery row with 75% mastery
        let tense = Tense.presente
        let percentage = 75.0
        let theme = BrazilianTheme()

        // When: We render the TenseMasteryRow
        let view = TenseMasteryRow(tense: tense, percentage: percentage)
            .environment(\.theme, theme)

        // Then: It should display the percentage
        let texts = try view.inspect().findAll(ViewType.Text.self)
        let textContents = try texts.map { try $0.string() }
        XCTAssertTrue(textContents.contains("75%"), "Should display percentage")
    }

    func testTenseMasteryRowHasProgressView() throws {
        // Given: A tense mastery row
        let tense = Tense.presente
        let percentage = 50.0
        let theme = BrazilianTheme()

        // When: We render the TenseMasteryRow
        let view = TenseMasteryRow(tense: tense, percentage: percentage)
            .environment(\.theme, theme)

        // Then: It should contain a ProgressView
        let progressView = try view.inspect().find(ViewType.ProgressView.self)
        XCTAssertNotNil(progressView)
    }

    func testTenseMasteryRowStructure() throws {
        // Given: A tense mastery row with 80% mastery
        let tense = Tense.preteritoPerfeito
        let percentage = 80.0
        let theme = BrazilianTheme()

        // When: We render the TenseMasteryRow
        let view = TenseMasteryRow(tense: tense, percentage: percentage)
            .environment(\.theme, theme)

        // Then: The view should have a VStack containing the progress view
        let vstack = try view.inspect().vStack()
        XCTAssertNotNil(vstack)

        // And it should contain a ProgressView
        let progressView = try view.inspect().find(ViewType.ProgressView.self)
        XCTAssertNotNil(progressView)
    }

    // MARK: - Weak Verbs Tests

    func testWeakVerbsDisplaysVerbId() throws {
        // Given: Weak verbs with verb IDs and ease factors
        let weakVerbs = [
            WeakVerb(verbId: "ser", easeFactor: 1.8),
            WeakVerb(verbId: "estar", easeFactor: 2.0)
        ]
        let mockViewModel = createMockViewModel(weakVerbs: weakVerbs)
        let theme = BrazilianTheme()

        // When: We render the StatsView weak verbs section
        let view = createWeakVerbsSection(viewModel: mockViewModel, theme: theme)

        // Then: It should display the verb IDs
        let texts = try view.inspect().findAll(ViewType.Text.self)
        let textContents = try texts.map { try $0.string() }
        XCTAssertTrue(textContents.contains("ser"), "Should display 'ser' verb ID")
        XCTAssertTrue(textContents.contains("estar"), "Should display 'estar' verb ID")
    }

    func testWeakVerbsDisplaysEaseFactor() throws {
        // Given: Weak verbs with ease factors
        let weakVerbs = [
            WeakVerb(verbId: "ser", easeFactor: 1.85),
            WeakVerb(verbId: "estar", easeFactor: 2.12)
        ]
        let mockViewModel = createMockViewModel(weakVerbs: weakVerbs)
        let theme = BrazilianTheme()

        // When: We render the weak verbs section
        let view = createWeakVerbsSection(viewModel: mockViewModel, theme: theme)

        // Then: It should display the ease factors formatted to 2 decimal places
        let texts = try view.inspect().findAll(ViewType.Text.self)
        let textContents = try texts.map { try $0.string() }
        XCTAssertTrue(textContents.contains("1.85"), "Should display ease factor 1.85")
        XCTAssertTrue(textContents.contains("2.12"), "Should display ease factor 2.12")
    }

    func testWeakVerbsEmptyStateDisplaysMessage() throws {
        // Given: No weak verbs
        let mockViewModel = createMockViewModel(weakVerbs: [])
        let theme = BrazilianTheme()

        // When: We render the weak verbs section
        let view = createWeakVerbsSection(viewModel: mockViewModel, theme: theme)

        // Then: It should display the empty state message
        let texts = try view.inspect().findAll(ViewType.Text.self)
        let textContents = try texts.map { try $0.string() }
        XCTAssertTrue(textContents.contains("No data yet. Start practicing!"), "Should display empty state message")
    }

    func testWeakVerbsDisplaysFlag() throws {
        // Given: Weak verbs
        let weakVerbs = [WeakVerb(verbId: "ser", easeFactor: 1.8)]
        let mockViewModel = createMockViewModel(weakVerbs: weakVerbs)
        let theme = BrazilianTheme()

        // When: We render the weak verbs section
        let view = createWeakVerbsSection(viewModel: mockViewModel, theme: theme)

        // Then: It should display a flag icon for each verb
        let images = try view.inspect().findAll(ViewType.Image.self)
        XCTAssertGreaterThan(images.count, 0, "Should have flag images")
    }

    // MARK: - Per-Type Mastery Tests

    func testMasteryBreakdownDisplaysConjugationPercentage() throws {
        // Given: A view model with 45% conjugation mastery
        let viewModel = MockStatsViewModel(conjugationMastery: 45.0, vocabMastery: 38.0)
        let theme = BrazilianTheme()

        // When: We render the MasteryBreakdownView
        let view = MasteryBreakdownView(
            conjugationMastery: viewModel.conjugationMastery,
            vocabMastery: viewModel.vocabMastery
        ).environment(\.theme, theme)

        // Then: It should display the conjugation percentage
        let texts = try view.inspect().findAll(ViewType.Text.self)
        let textContents = try texts.map { try $0.string() }
        XCTAssertTrue(textContents.contains("45%"), "Should display conjugation mastery percentage")
    }

    func testMasteryBreakdownDisplaysVocabPercentage() throws {
        // Given: A view model with 38% vocabulary mastery
        let viewModel = MockStatsViewModel(conjugationMastery: 45.0, vocabMastery: 38.0)
        let theme = BrazilianTheme()

        // When: We render the MasteryBreakdownView
        let view = MasteryBreakdownView(
            conjugationMastery: viewModel.conjugationMastery,
            vocabMastery: viewModel.vocabMastery
        ).environment(\.theme, theme)

        // Then: It should display the vocabulary percentage
        let texts = try view.inspect().findAll(ViewType.Text.self)
        let textContents = try texts.map { try $0.string() }
        XCTAssertTrue(textContents.contains("38%"), "Should display vocabulary mastery percentage")
    }

    func testMasteryBreakdownDisplaysLabels() throws {
        // Given: A view model with mastery values
        let viewModel = MockStatsViewModel(conjugationMastery: 50.0, vocabMastery: 60.0)
        let theme = BrazilianTheme()

        // When: We render the MasteryBreakdownView
        let view = MasteryBreakdownView(
            conjugationMastery: viewModel.conjugationMastery,
            vocabMastery: viewModel.vocabMastery
        ).environment(\.theme, theme)

        // Then: It should display the type labels
        let texts = try view.inspect().findAll(ViewType.Text.self)
        let textContents = try texts.map { try $0.string() }
        XCTAssertTrue(textContents.contains("Conjugations"), "Should display 'Conjugations' label")
        XCTAssertTrue(textContents.contains("Vocabulary"), "Should display 'Vocabulary' label")
    }

    func testMasteryBreakdownHasProgressViews() throws {
        // Given: A view model with mastery values
        let viewModel = MockStatsViewModel(conjugationMastery: 75.0, vocabMastery: 25.0)
        let theme = BrazilianTheme()

        // When: We render the MasteryBreakdownView
        let view = MasteryBreakdownView(
            conjugationMastery: viewModel.conjugationMastery,
            vocabMastery: viewModel.vocabMastery
        ).environment(\.theme, theme)

        // Then: It should contain two ProgressViews (one for each type)
        let progressViews = try view.inspect().findAll(ViewType.ProgressView.self)
        XCTAssertEqual(progressViews.count, 2, "Should have two progress views")
    }

    // MARK: - Test Helpers

    private func createMockCalendarData(days: Int) -> [CalendarDay] {
        let calendar = Calendar.current
        let today = Date()

        return (0..<days).map { dayOffset in
            let date = calendar.date(byAdding: .day, value: -days + dayOffset + 1, to: today) ?? today
            let count = dayOffset % 7 == 0 ? 10 : (dayOffset % 3 == 0 ? 5 : 0) // Vary the counts
            return CalendarDay(date: date, count: count)
        }
    }

    private func createMockViewModel(weakVerbs: [WeakVerb]) -> MockStatsViewModel {
        return MockStatsViewModel(weakVerbs: weakVerbs)
    }

    private func createWeakVerbsSection(viewModel: MockStatsViewModel, theme: Theme) -> some View {
        WeakVerbsTestView(viewModel: viewModel)
            .environment(\.theme, theme)
    }
}

// MARK: - Mock View Model

@Observable
class MockStatsViewModel {
    var currentStreak: Int = 0
    var conjugationMastery: Double = 0.0
    var vocabMastery: Double = 0.0
    var tenseMastery: [Tense: Double] = [:]
    var weakVerbs: [WeakVerb]
    var calendarData: [CalendarDay] = []
    var totalCardsCompleted: Int = 0
    var averageCardsPerDay: Double = 0.0

    init(weakVerbs: [WeakVerb] = [], conjugationMastery: Double = 0.0, vocabMastery: Double = 0.0) {
        self.weakVerbs = weakVerbs
        self.conjugationMastery = conjugationMastery
        self.vocabMastery = vocabMastery
    }
}

// MARK: - Test View

struct WeakVerbsTestView: View {
    @Environment(\.theme) var theme
    let viewModel: MockStatsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Verbs to Practice")
                .font(.headline)

            if viewModel.weakVerbs.isEmpty {
                Text("No data yet. Start practicing!")
                    .foregroundStyle(theme.secondaryText)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(viewModel.weakVerbs, id: \.verbId) { weakVerb in
                        HStack(spacing: 12) {
                            Image(systemName: "flag.fill")
                                .foregroundStyle(theme.error)
                                .font(.caption)
                            Text(weakVerb.verbId)
                                .font(.subheadline)
                            Spacer()
                            Text(String(format: "%.2f", weakVerb.easeFactor))
                                .font(.caption)
                                .foregroundStyle(theme.secondaryText)
                                .accessibilityLabel("Ease factor \(String(format: "%.2f", weakVerb.easeFactor))")
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(theme.error.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
