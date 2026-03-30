# Plan: Dual Practice Cards Home Screen

**Implements:** Design A from `docs/ideas/2026-01-22-split-practice-modes-home-screen.md`
**Date:** 2026-01-22

---

## Summary

Replace the current single-CTA home screen (stats card + session type text + "Praticar" button) with two stacked, independently tappable glass cards -- one for conjugation, one for vocabulary. Each card shows mastery percentage, due count, and is directly tappable to start that practice mode.

---

## Decisions on Ambiguity

| Question | Decision | Rationale |
|----------|----------|-----------|
| Circular gauge vs simple text for mastery? | Simple text (percentage) | `Gauge` with `.accessoryCircularCapacity` requires iOS 16+ gauge styles that render too small in this context. A large bold percentage is more readable over the glass background. YAGNI -- add rings later if desired. |
| iOS 26 zoom transition? | Yes | Target is iOS 26. Use `.navigationTransition(.zoom(sourceID:in:))` paired with `.matchedTransitionSource(id:in:)` for a satisfying card-to-practice animation. |
| Per-mode streak? | No, single combined streak | `CachedStats` only tracks one `currentStreak`. Per-mode streaks would require Core schema changes. YAGNI. |
| "Caught up" state allow new cards? | Yes, card is always tappable | `CardSelector` already fills remaining slots with new cards when no due cards exist. The card just shows "All caught up" text instead of "X due". |
| Where does PracticeCardView live? | `ViaVeredaApp/Sources/Features/Home/` | It combines domain data (mastery, due count) with UI. Not a pure design-system component. |
| What about `UserSettings.conjugationPracticeEnabled == false`? | Hide that card entirely | If a practice type is disabled in settings, don't show its card. Show single card centered. |
| Remove unused ViewModel properties? | Yes, delete dead code | `selectedSessionType`, `effectiveSessionType`, `canSwitchSessionType`, `effectiveDueCount`, `alternativeSessionTypeLabel`, `switchSessionType()` are all replaced by direct per-type properties. |
| Localization of card titles? | Use existing `LocalizedStringKey` pattern | Add new keys to `Localizable.strings`. |

---

## Architecture Impact

```
ViaVeredaCore:   NO CHANGES (CachedStats already has per-type mastery)
ViaVeredaUI:     NO CHANGES (existing .glassCard() is reused)
ViaVeredaApp:    4 files modified, 1 file added
```

**Files modified:**
1. `ViaVeredaApp/Sources/Features/Home/HomeViewModel.swift` - Expose per-type data, parameterize getSessionCards
2. `ViaVeredaApp/Sources/Features/Home/HomeView.swift` - New layout with dual cards + zoom transitions
3. `ViaVeredaApp/Sources/Features/Navigation.swift` - Add `lastSessionType` to NavigationRouter for zoom source ID
4. `ViaVeredaApp/Sources/Localization/en.lproj/Localizable.strings` - New string keys

**Files added:**
1. `ViaVeredaApp/Sources/Features/Home/PracticeCardView.swift` - Reusable card component

**Files with test changes:**
1. `ViaVeredaApp/Tests/UnitTests/HomeViewTests.swift` - Updated identifiers + new card tests

---

## Work Units

### Unit 1: HomeViewModel Changes

**File:** `ViaVeredaApp/Sources/Features/Home/HomeViewModel.swift`
**Owner:** Agent A
**Depends on:** Nothing
**Produces:** Updated HomeViewModel with per-type properties

#### Changes

**ADD** these properties (after line 14):
```swift
private(set) var conjugationMastery: Double = 0.0
private(set) var vocabularyMastery: Double = 0.0
private(set) var conjugationDueCount: Int = 0
private(set) var vocabularyDueCount: Int = 0
private(set) var conjugationEnabled: Bool = true
private(set) var vocabularyEnabled: Bool = true
```

**REMOVE** these properties and methods (lines 16-74):
- `sessionRecommendation` (private(set) var)
- `selectedSessionType` (var)
- `effectiveSessionType` (computed)
- `canSwitchSessionType` (computed)
- `effectiveDueCount` (computed)
- `alternativeSessionTypeLabel` (computed)
- `switchSessionType()` (method)

**MODIFY** `loadData()` (line 76-156):
After the session recommendation is computed (line 135), add:
```swift
self.conjugationDueCount = self.sessionRecommendation?.conjugationDueCount ?? 0
self.vocabularyDueCount = self.sessionRecommendation?.vocabularyDueCount ?? 0

// Per-type mastery from cached stats
self.conjugationMastery = stats?.conjugationMastery ?? 0.0
self.vocabularyMastery = stats?.vocabMastery ?? 0.0

// Settings-based visibility
self.conjugationEnabled = settings.conjugationPracticeEnabled
self.vocabularyEnabled = settings.vocabularyPracticeEnabled
```

Keep `sessionRecommendation` as a `private` var (not `private(set)`) since it's only used internally now.

Remove assignment to `self.dueCardCount` (line 125) -- no longer needed.

**MODIFY** `getSessionCards()` signature (line 158):
Change from:
```swift
func getSessionCards() async -> [AnyCard] {
```
To:
```swift
func getSessionCards(for type: SessionType) async -> [AnyCard] {
```

Inside, replace `switch effectiveSessionType {` with `switch type {`.

**REMOVE** the `dueCardCount` property (line 12) -- replaced by per-type counts.

**KEEP** `currentStreak` and `mastery` as-is (streak is shown in the header).

Actually, remove `mastery` too -- it's replaced by per-type mastery values. Keep `currentStreak`.

#### Verification

After changes, these should be the public observable properties:
```swift
private(set) var currentStreak: Int = 0
private(set) var conjugationMastery: Double = 0.0
private(set) var vocabularyMastery: Double = 0.0
private(set) var conjugationDueCount: Int = 0
private(set) var vocabularyDueCount: Int = 0
private(set) var conjugationEnabled: Bool = true
private(set) var vocabularyEnabled: Bool = true
```

And these public methods:
```swift
func loadData() async
func getSessionCards(for type: SessionType) async -> [AnyCard]
```

---

### Unit 2: PracticeCardView Component

**File:** `ViaVeredaApp/Sources/Features/Home/PracticeCardView.swift` (NEW)
**Owner:** Agent B
**Depends on:** Nothing
**Produces:** Reusable card view for home screen

#### Specification

```swift
import SwiftUI
import ViaVeredaUI

struct PracticeCardView: View {
    let title: LocalizedStringKey
    let dueCount: Int
    let mastery: Double  // 0.0 to 100.0 (percentage)
    let color: Color
    let action: () -> Void

    @Environment(\.theme) var theme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                // Left: mastery percentage in large bold text
                Text(String(format: "%.0f%%", mastery))
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                    .frame(width: 80)

                // Middle: title + due count
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(theme.text)

                    Text(dueCountText)
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                }

                Spacer()

                // Right: chevron affordance
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(theme.secondaryText)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .frame(minHeight: 80)
        }
        .buttonStyle(.plain)
        .glassCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityDescription)
        .accessibilityHint("practice.card.hint")
    }

    private var dueCountText: String {
        if dueCount > 0 {
            return "\(dueCount) card\(dueCount == 1 ? "" : "s") due"
        } else {
            return String(localized: "practice.card.caught_up")
        }
    }

    private var accessibilityDescription: String {
        "\(title): \(dueCount) cards due, \(String(format: "%.0f", mastery))% mastered"
    }
}
```

#### Design Notes

- Uses `.buttonStyle(.plain)` to avoid default button chrome while keeping tap area
- `.glassCard()` from ViaVeredaUI provides the glass morphism background
- Chevron provides standard iOS affordance for "tap to navigate"
- `minHeight: 80` ensures comfortable touch target (exceeds 44pt minimum)
- Color parameter lets conjugation use `theme.primary` (green) and vocabulary use `theme.accent` (blue)

#### Accessibility Identifiers

Add these for test targeting:
```swift
.accessibilityIdentifier("practiceCard.\(identifierSuffix)")
```

Where `identifierSuffix` is passed as an additional parameter: `"conjugation"` or `"vocabulary"`.

Updated init:
```swift
let accessibilityID: String  // "conjugation" or "vocabulary"
```

And add to the Button:
```swift
.accessibilityIdentifier("practiceCard.\(accessibilityID)")
```

---

### Unit 3: HomeView Rewrite + Navigation.swift Update

**Files:** `ViaVeredaApp/Sources/Features/Home/HomeView.swift`, `ViaVeredaApp/Sources/Features/Navigation.swift`
**Owner:** Agent C
**Depends on:** Unit 1 (HomeViewModel API), Unit 2 (PracticeCardView)
**Produces:** New home screen layout with zoom transitions

#### Navigation.swift Changes

Add a `lastSessionType` property to `NavigationRouter` so the zoom transition knows which card to animate from:

```swift
@Observable
final class NavigationRouter {
    var path = NavigationPath()
    var showingSettings = false
    var sessionCards: [AnyCard] = []

    /// Tracks which session type was last started (for zoom transition source)
    var lastSessionType: SessionType?

    func navigateToPractice(cards: [AnyCard], type: SessionType) {
        sessionCards = cards
        lastSessionType = type
        path.append(AppDestination.practiceSession)
    }

    // ... rest unchanged (showSettings, hideSettings, popToRoot, pop)
}
```

Update `navigateToPractice` to accept and store the `type` parameter. Update `popToRoot()` and `pop()` to also clear `lastSessionType`:

```swift
func popToRoot() {
    path = NavigationPath()
    sessionCards = []
    lastSessionType = nil
}

func pop() {
    guard !path.isEmpty else { return }
    path.removeLast()
    if path.isEmpty {
        sessionCards = []
        lastSessionType = nil
    }
}
```

#### HomeView Full Replacement

Replace the entire file content. Uses `@Namespace` for zoom transition source matching.

```swift
import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

struct HomeView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.theme) var theme
    @State private var viewModel: HomeViewModel?
    @State private var router = NavigationRouter()
    @Namespace private var practiceTransition

    var body: some View {
        NavigationStack(path: $router.path) {
            VStack(spacing: 24) {
                Spacer()

                // Streak banner
                streakBanner

                // Practice cards
                if viewModel?.conjugationEnabled == true {
                    PracticeCardView(
                        title: "practice.card.conjugations",
                        dueCount: viewModel?.conjugationDueCount ?? 0,
                        mastery: viewModel?.conjugationMastery ?? 0.0,
                        color: theme.primary,
                        accessibilityID: "conjugation",
                        action: { startPractice(.conjugation) }
                    )
                    .matchedTransitionSource(id: "conjugation", in: practiceTransition)
                }

                if viewModel?.vocabularyEnabled == true {
                    PracticeCardView(
                        title: "practice.card.vocabulary",
                        dueCount: viewModel?.vocabularyDueCount ?? 0,
                        mastery: viewModel?.vocabularyMastery ?? 0.0,
                        color: theme.accent,
                        accessibilityID: "vocabulary",
                        action: { startPractice(.vocabulary) }
                    )
                    .matchedTransitionSource(id: "vocabulary", in: practiceTransition)
                }

                Spacer()
            }
            .padding()
            .background { BackgroundView() }
            .navigationTitle("Via Vereda")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        router.showSettings()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityIdentifier("settingsButton")
                }
            }
            .sheet(isPresented: $router.showingSettings) {
                SettingsView()
            }
            .onChange(of: router.showingSettings) { oldValue, newValue in
                if oldValue == true && newValue == false {
                    Task {
                        await viewModel?.loadData()
                    }
                }
            }
            .navigationDestination(for: AppDestination.self) { destination in
                switch destination {
                case .practiceSession:
                    PracticeSessionView(cards: router.sessionCards)
                        .navigationTransition(
                            .zoom(sourceID: router.lastSessionType?.rawValue ?? "conjugation",
                                  in: practiceTransition)
                        )
                case .settings:
                    SettingsView()
                }
            }
        }
        .background(Color.clear)
        .environment(router)
        .task {
            if viewModel == nil {
                viewModel = dependencies.makeHomeViewModel()
            }
            await viewModel?.loadData()
        }
    }

    // MARK: - Subviews

    private var streakBanner: some View {
        HStack(spacing: 4) {
            Text("\(viewModel?.currentStreak ?? 0)")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(theme.primary)
            Text("streak.days")
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)
        }
        .accessibilityIdentifier("streakBanner")
    }

    // MARK: - Actions

    private func startPractice(_ type: SessionType) {
        Task {
            if let vm = viewModel {
                let cards = await vm.getSessionCards(for: type)
                router.navigateToPractice(cards: cards, type: type)
            }
        }
    }
}
```

#### Zoom Transition Details

- `.matchedTransitionSource(id: "conjugation", in: practiceTransition)` marks each card as a zoom source
- `.navigationTransition(.zoom(sourceID:in:))` on the destination view animates from the matching source
- The source ID uses `SessionType.rawValue` ("conjugation" or "vocabulary") to match the correct card
- `@Namespace` is declared on HomeView and shared via the `in:` parameter

#### Key Changes from Current

1. **Removed** `statsCard` (replaced by per-card mastery + streak banner)
2. **Removed** `sessionTypeIndicator` (replaced by per-card due count)
3. **Removed** `practiceButton` (replaced by per-card tap action)
4. **Removed** `selectedLevels` and `selectedTenses` state (unused)
5. **Added** `streakBanner` (minimal streak display)
6. **Added** two `PracticeCardView` instances
7. **Changed** BackgroundView to use `.background { }` modifier (per CLAUDE.md best practice for keyboard avoidance, though no text input here it's still the preferred pattern)
8. **Added** `startPractice(_ type:)` helper method

#### Accessibility Identifiers (for tests)

Old identifiers removed:
- `"startPracticeButton"`
- `"sessionTypeIndicator"`
- `"sessionTypeSwitchButton"`
- `"cards.due"`
- `"mastery.percentage"`

New identifiers:
- `"practiceCard.conjugation"` (the conjugation card button)
- `"practiceCard.vocabulary"` (the vocabulary card button)
- `"streakBanner"` (streak display)
- `"settingsButton"` (unchanged)

---

### Unit 4: Localization

**File:** `ViaVeredaApp/Sources/Localization/en.lproj/Localizable.strings`
**Owner:** Agent B (same as Unit 2, no conflicts)
**Depends on:** Nothing

#### New Keys to Add

```
/* Home Screen - Practice Cards */
"practice.card.conjugations" = "Conjugations";
"practice.card.vocabulary" = "Vocabulary";
"practice.card.caught_up" = "All caught up!";
"practice.card.hint" = "Double tap to start practice";
```

#### Keys to Remove (optional cleanup)

These are no longer referenced:
```
"cards.due" (was used in statsCard)
"mastery.percentage" (was used in statsCard)
```

Keep `"streak.days"` (still used in streakBanner).
Keep `"practice.button.start"` (may be used elsewhere or can be removed).

**Also update:** `ViaVeredaApp/Sources/Localization/pt-BR.lproj/Localizable.strings`
```
/* Home Screen - Practice Cards */
"practice.card.conjugations" = "Conjugações";
"practice.card.vocabulary" = "Vocabulário";
"practice.card.caught_up" = "Tudo em dia!";
"practice.card.hint" = "Toque duas vezes para praticar";
```

---

### Unit 5: Tests

**File:** `ViaVeredaApp/Tests/UnitTests/HomeViewTests.swift`
**Owner:** Agent D
**Depends on:** Units 1, 2, 3 complete

#### HomeViewModel Tests (new, or update existing)

Test the new ViewModel API using the existing mock patterns from `StatsViewModelTests.swift`:

```swift
@MainActor
final class HomeViewModelTests: XCTestCase {

    // MARK: - Mocks (if not already defined elsewhere)

    final class MockCardSelector: CardSelector, @unchecked Sendable {
        var cardsToReturn: [ConjugationCard] = []
        func selectCardsForSession(
            allCards: [ConjugationCard],
            practiceRecords: [String: PracticeRecord],
            settings: UserSettings,
            preset: Preset?,
            maxCards: Int
        ) -> [ConjugationCard] {
            cardsToReturn
        }
    }

    final class MockPracticeRepository: PracticeRepository, @unchecked Sendable {
        var records: [PracticeRecord] = []
        func getAllRecords() async throws -> [PracticeRecord] { records }
        // ... other protocol requirements with empty implementations
    }

    final class MockSettingsRepository: SettingsRepository, @unchecked Sendable {
        var settings = UserSettings()
        func getSettings() async throws -> UserSettings { settings }
        func saveSettings(_ settings: UserSettings) async throws {}
    }

    // MARK: - Tests

    func testLoadDataPopulatesPerTypeMastery() async {
        // Given: stats with conjugationMastery=72, vocabMastery=48
        // When: loadData() is called
        // Then: vm.conjugationMastery == 72.0, vm.vocabularyMastery == 48.0
    }

    func testLoadDataPopulatesPerTypeDueCounts() async {
        // Given: SessionTypeRecommendation with conjugationDueCount=12, vocabularyDueCount=8
        // When: loadData() is called
        // Then: vm.conjugationDueCount == 12, vm.vocabularyDueCount == 8
    }

    func testGetSessionCardsForConjugation() async {
        // Given: configured mocks
        // When: getSessionCards(for: .conjugation) is called
        // Then: returns [AnyCard.conjugation(...)]
    }

    func testGetSessionCardsForVocabulary() async {
        // Given: configured mocks
        // When: getSessionCards(for: .vocabulary) is called
        // Then: returns [AnyCard.vocabulary(...)]
    }

    func testDisabledConjugationHidesCard() async {
        // Given: settings.conjugationPracticeEnabled = false
        // When: loadData() is called
        // Then: vm.conjugationEnabled == false
    }

    func testDisabledVocabularyHidesCard() async {
        // Given: settings.vocabularyPracticeEnabled = false
        // When: loadData() is called
        // Then: vm.vocabularyEnabled == false
    }
}
```

#### HomeView Accessibility Tests (update existing)

Update to test new identifiers:
```swift
// Test that conjugation card exists with correct identifier
// Test that vocabulary card exists with correct identifier
// Test that streak banner shows correct value
// Test that settings button still works
// Test that tapping a card navigates to practice
```

---

## Xcode Project File Update

**File:** `ViaVeredaApp/ViaVeredaApp.xcodeproj/project.pbxproj`
**Owner:** Orchestrator (after Agent B creates PracticeCardView.swift)

The new file must be registered in the Xcode project. Three edits needed:

### 1. Add PBXFileReference (after line 76, near other Home files)

```
		AAF0000112345678PRACTICE /* PracticeCardView.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = PracticeCardView.swift; sourceTree = "<group>"; };
```

### 2. Add to Home group children (line 154-162)

```
	DDD269702EF6018400B00927 /* Home */ = {
		isa = PBXGroup;
		children = (
			DDD2696E2EF6018400B00927 /* HomeView.swift */,
			DDD2696F2EF6018400B00927 /* HomeViewModel.swift */,
			AAF0000112345678PRACTICE /* PracticeCardView.swift */,
		);
		path = Home;
		sourceTree = "<group>";
	};
```

### 3. Add PBXBuildFile + Sources entry

Add build file reference (near line 27-31):
```
		AAF0000212345678PRACTICE /* PracticeCardView.swift in Sources */ = {isa = PBXBuildFile; fileRef = AAF0000112345678PRACTICE /* PracticeCardView.swift */; };
```

Add to Sources build phase (line 373 block):
```
				AAF0000212345678PRACTICE /* PracticeCardView.swift in Sources */,
```

**Note:** The hex ID `AAF0000112345678PRACTICE` is a placeholder. Generate a unique 24-char hex ID (e.g., using `ruby -e "puts SecureRandom.hex(12).upcase"` or match the style of existing IDs like `DDD2696E2EF6018400B00927`).

---

## Execution Order (for Orchestrator)

```
Phase 1 (Parallel):
  ├── Agent A: Unit 1 (HomeViewModel.swift)
  ├── Agent B: Unit 2 (PracticeCardView.swift) + Unit 4 (Localization)
  │
Phase 2 (Sequential, after Phase 1):
  ├── Orchestrator: Add PracticeCardView.swift to project.pbxproj
  └── Agent C: Unit 3 (HomeView.swift)
      │
Phase 3 (Sequential, after Phase 2):
  └── Agent D: Unit 5 (Tests)
      │
Phase 4 (Orchestrator):
  └── Build verification: xcodebuild build ... 2>&1 | xcsift -f toon
  └── Test verification: swift test --package-path Packages/ViaVeredaCore 2>&1 | xcsift -f toon
  └── Code review: spec compliance check
```

---

## Agent Context Packages

Each agent gets ONLY the context it needs (minimizes token usage):

### Agent A Context (HomeViewModel)
- This plan's Unit 1 section
- Current `HomeViewModel.swift` (203 lines)
- `SessionTypeRecommendation` struct signature (from `SessionTypeSelector.swift`)
- `CachedStats` struct signature (from `StatsRepository.swift`)
- `UserSettings` struct signature (from `SettingsRepository.swift`)

### Agent B Context (PracticeCardView + Localization)
- This plan's Unit 2 + Unit 4 sections
- `GlassMorphism.swift` (the `.glassCard()` modifier)
- `Theme.swift` (the theme protocol and environment key)
- Current `Localizable.strings` (for key format patterns)

### Agent C Context (HomeView + Navigation)
- This plan's Unit 3 section (includes Navigation.swift changes)
- Current `HomeView.swift` (159 lines)
- Current `Navigation.swift` (NavigationRouter, 69 lines) -- will be modified
- Agent A's output (final HomeViewModel API)
- Agent B's output (PracticeCardView interface)
- CLAUDE.md BackgroundView best practice (use `.background { }` not ZStack)
- iOS 26 zoom transition API: `.matchedTransitionSource(id:in:)` + `.navigationTransition(.zoom(sourceID:in:))`

### Agent D Context (Tests)
- This plan's Unit 5 section
- Current `HomeViewTests.swift`
- Current `StatsViewModelTests.swift` (for mock patterns)
- Agent A/B/C outputs (final implementations)
- Test running commands from CLAUDE.md

---

## Verification Checklist

After all agents complete:

- [ ] `xcodebuild build` succeeds with zero errors
- [ ] `swift test --package-path Packages/ViaVeredaCore` passes (no Core changes, sanity check)
- [ ] App-level tests pass (updated identifiers, new ViewModel tests)
- [ ] No ViaVeredaCore changes (golden rule: Core has no UI knowledge)
- [ ] No ViaVeredaUI changes (golden rule: UI has no Core knowledge)
- [ ] HomeView uses `.background { BackgroundView() }` not ZStack
- [ ] PracticeCardView uses `.glassCard()` modifier
- [ ] Removed properties don't appear anywhere in codebase
- [ ] Localization keys exist in both en.lproj (and pt.lproj if it exists)
- [ ] Accessibility identifiers are unique and descriptive
- [ ] No unused imports or dead code
- [ ] Zoom transition: each PracticeCardView has `.matchedTransitionSource(id:in:)`
- [ ] Zoom transition: PracticeSessionView destination has `.navigationTransition(.zoom(sourceID:in:))`
- [ ] NavigationRouter.navigateToPractice accepts `type` parameter

---

## Out of Scope (Explicitly Not Doing)

- Activity rings / circular Gauge (YAGNI -- simple percentage text is sufficient)
- Per-mode streaks (CachedStats doesn't track them)
- Widget support (separate feature)
- "Practice both" mixed mode (separate feature)
- Weekly heatmap (belongs in StatsView, not home)
- Haptic feedback on card tap (can add later, one line)
- AppDependencies.swift changes (HomeViewModel init signature unchanged)
- Liquid Glass `.glassEffect()` modifier (existing `.glassCard()` already provides glass morphism)
