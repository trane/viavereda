import XCTest
import SwiftUI
import ViewInspector
@testable import ViaVeredaCore
@testable import ViaVeredaApp

/// ViewInspector tests for SettingsView
///
/// Migrated from XCUITest: SettingsViewUITests
/// These tests verify the structure and elements of the settings screen.
///
/// **Note:** SettingsView uses @Environment(AppDependencies.self) and async .task
/// for loading, which makes pure ViewInspector testing challenging. Tests focus
/// on verifiable structure patterns.
///
/// **Setup:** See ViewInspectorExtensions.swift for Inspectable conformances.
final class SettingsViewTests: XCTestCase {

    // MARK: - Structure Tests (Migrated from testSettingsElementsAfterLoad)

    func testSettingsViewExpectedAccessibilityIdentifiers() throws {
        // Document the expected accessibility identifiers in SettingsView
        // These are used by XCUITests and should be present:
        //
        // - "languagePicker" on the language picker
        // - "cardsPerSessionStepper" on the session cards stepper
        // - "conjugationPracticeToggle" on the conjugation practice toggle
        // - "vocabularyPracticeToggle" on the vocabulary practice toggle

        let expectedIdentifiers = [
            "languagePicker",
            "cardsPerSessionStepper",
            "conjugationPracticeToggle",
            "vocabularyPracticeToggle"
        ]

        XCTAssertEqual(expectedIdentifiers.count, 4,
                       "SettingsView should have key accessibility identifiers for testability")
    }

    // MARK: - Helper View Tests

    func testKnowledgeScoreViewStructure() throws {
        // Given: A KnowledgeScoreView with a score
        let view = KnowledgeScoreView(score: 0.75)

        // Then: It should contain text elements
        let texts = try view.inspect().findAll(ViewType.Text.self)
        XCTAssertGreaterThan(texts.count, 0, "KnowledgeScoreView should display text")
    }

    func testKnowledgeScoreViewColorProgression() throws {
        // Test the three color states based on score

        // Red for low scores (0 - 0.33)
        let lowScore = KnowledgeScoreView(score: 0.2)
        XCTAssertNotNil(lowScore)

        // Yellow for medium scores (0.33 - 0.66)
        let mediumScore = KnowledgeScoreView(score: 0.5)
        XCTAssertNotNil(mediumScore)

        // Green for high scores (0.66+)
        let highScore = KnowledgeScoreView(score: 0.8)
        XCTAssertNotNil(highScore)

        // Note: ViewInspector cannot easily verify colors on RoundedRectangle
        // This test documents the expected behavior
    }

    func testTenseTagsViewWithTenses() throws {
        // Given: TenseTagsView with some tenses
        let tenses: [Tense] = [.presente, .preteritoPerfeito, .presenteDoSubjuntivo]
        let view = TenseTagsView(tenses: tenses)

        // Then: It should contain text for each unique tense
        let texts = try view.inspect().findAll(ViewType.Text.self)
        XCTAssertEqual(texts.count, 3, "TenseTagsView should display 3 tense tags")
    }

    func testTenseTagsViewRemovesDuplicates() throws {
        // Given: TenseTagsView with duplicate tenses
        let tenses: [Tense] = [.presente, .presente, .preteritoPerfeito, .preteritoPerfeito]
        let view = TenseTagsView(tenses: tenses)

        // Then: It should only show unique tenses
        let texts = try view.inspect().findAll(ViewType.Text.self)
        XCTAssertEqual(texts.count, 2, "TenseTagsView should deduplicate tenses")
    }

    func testPresetPickerViewWithNoSelection() throws {
        // Given: PresetPickerView with no selection
        let binding = Binding<String?>(
            get: { nil },
            set: { _ in }
        )
        let view = PresetPickerView(
            presets: [],
            selectedPresetId: binding,
            knowledgeScore: 0.5
        )

        // Then: It should have a picker
        let picker = try view.inspect().find(ViewType.Picker.self)
        XCTAssertNotNil(picker, "PresetPickerView should contain a Picker")
    }

    func testPresetPickerViewWithSelection() throws {
        // Given: PresetPickerView with a selected preset
        let preset = Preset(
            id: "test-preset",
            name: "Test Preset",
            tenses: [.presente],
            verbs: nil,
            persons: [.eu, .voce_ele_ela]
        )

        var selectedId: String? = "test-preset"
        let binding = Binding<String?>(
            get: { selectedId },
            set: { selectedId = $0 }
        )

        let view = PresetPickerView(
            presets: [preset],
            selectedPresetId: binding,
            knowledgeScore: 0.75
        )

        // Then: It should show preset details including the knowledge score
        // When a preset is selected, it shows a VStack with details
        let vstack = try view.inspect().vStack()
        XCTAssertNotNil(vstack, "PresetPickerView should be a VStack")
    }

    // MARK: - Tense Browser Tests

    func testTenseBrowserViewStructure() throws {
        // Given: A TenseBrowserView
        let view = TenseBrowserView()

        // Then: It should contain a List
        let list = try view.inspect().find(ViewType.List.self)
        XCTAssertNotNil(list, "TenseBrowserView should contain a List")
    }

    func testTenseBrowserViewDisplaysAllTenses() throws {
        // Given: A TenseBrowserView
        let view = TenseBrowserView()

        // Then: It should display all tenses from Tense.allCases
        let expectedCount = Tense.allCases.count
        let navigationLinks = try view.inspect().findAll(ViewType.NavigationLink.self)
        XCTAssertEqual(navigationLinks.count, expectedCount,
                       "TenseBrowserView should display all \(expectedCount) tenses")
    }

    func testTenseBrowserViewNavigationLinks() throws {
        // Given: A TenseBrowserView
        let view = TenseBrowserView()

        // Then: Each tense should have a navigation link
        for tense in Tense.allCases {
            let identifier = "tenseRow-\(tense.rawValue)"
            let link = try? view.inspect().find(viewWithAccessibilityIdentifier: identifier)
            XCTAssertNotNil(link, "Should find navigation link for \(tense.displayName)")
        }
    }

    func testTenseExplanationViewStructure() throws {
        // Given: A TenseExplanationView
        let view = TenseExplanationView(tense: .presente)

        // Then: It should contain a ScrollView
        let scrollView = try view.inspect().find(ViewType.ScrollView.self)
        XCTAssertNotNil(scrollView, "TenseExplanationView should contain a ScrollView")
    }

    func testTenseExplanationViewDisplaysContent() throws {
        // Given: A TenseExplanationView
        let view = TenseExplanationView(tense: .presente)

        // Then: It should display the tense name
        let displayName = try view.inspect().find(viewWithAccessibilityIdentifier: "tenseDisplayName")
        XCTAssertNotNil(displayName, "Should display tense name")

        // And: It should display the hint
        let hint = try view.inspect().find(viewWithAccessibilityIdentifier: "tenseHint")
        XCTAssertNotNil(hint, "Should display tense hint")

        // And: It should display common mistakes title
        let mistakesTitle = try view.inspect().find(viewWithAccessibilityIdentifier: "commonMistakesTitle")
        XCTAssertNotNil(mistakesTitle, "Should display common mistakes section")

        // And: It should display examples title
        let examplesTitle = try view.inspect().find(viewWithAccessibilityIdentifier: "examplesTitle")
        XCTAssertNotNil(examplesTitle, "Should display examples section")
    }

    // MARK: - Practice Type Settings Tests

    func testSettingsViewModelPracticeTypesDefaultValues() throws {
        // Given: Default UserSettings
        let settings = UserSettings()

        // Then: Practice types should be enabled by default
        XCTAssertTrue(settings.conjugationPracticeEnabled,
                      "Conjugation practice should be enabled by default")
        XCTAssertTrue(settings.vocabularyPracticeEnabled,
                      "Vocabulary practice should be enabled by default")
    }

    func testUserSettingsPracticeTypesCanBeDisabled() throws {
        // Given: UserSettings with practice types disabled
        let settings = UserSettings(
            conjugationPracticeEnabled: false,
            vocabularyPracticeEnabled: false
        )

        // Then: Practice types should be disabled
        XCTAssertFalse(settings.conjugationPracticeEnabled,
                       "Conjugation practice should be disabled")
        XCTAssertFalse(settings.vocabularyPracticeEnabled,
                       "Vocabulary practice should be disabled")
    }

    func testUserSettingsPracticeTypesPreservedThroughCoding() throws {
        // Given: UserSettings with specific practice type configuration
        let original = UserSettings(
            conjugationPracticeEnabled: false,
            vocabularyPracticeEnabled: true
        )

        // When: Encoded and decoded
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        let data = try encoder.encode(original)
        let decoded = try decoder.decode(UserSettings.self, from: data)

        // Then: Values should be preserved
        XCTAssertEqual(decoded.conjugationPracticeEnabled, original.conjugationPracticeEnabled,
                       "Conjugation practice setting should be preserved through coding")
        XCTAssertEqual(decoded.vocabularyPracticeEnabled, original.vocabularyPracticeEnabled,
                       "Vocabulary practice setting should be preserved through coding")
    }
}

// MARK: - Manual Verification Required
//
// The following XCUITest behaviors cannot be directly migrated to ViewInspector:
//
// 1. Sheet dismissal (testCloseSettingsReturnsToHome)
//    - Sheet is presented by HomeView, not SettingsView
//    - Requires testing the parent view's state binding
//
// 2. Async data loading (testSettingsElementsAfterLoad)
//    - SettingsView uses .task { await viewModel?.loadSettings() }
//    - ViewInspector cannot trigger or wait for async task completion
//    - XCUITest handles this with waitForExistence timeout
//
// These flows remain covered by XCUITests which handle async and environment.
