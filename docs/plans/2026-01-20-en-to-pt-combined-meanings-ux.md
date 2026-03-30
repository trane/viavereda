# Implementation Plan: EN-to-PT Combined Meanings UX

**Status:** Ready for implementation
**Related idea:** `docs/ideas/2026-01-20-en-to-pt-combined-meanings-ux.md`
**Estimated effort:** 2-3 hours

---

## Summary

Replace the current slash-separated text display ("tongue / language / tongue") in EN-to-PT vocabulary practice with:

1. **During typing:** Horizontal glass pills showing deduplicated English translations
2. **After reveal:** Context breakdown showing each meaning with its context tag

This improves visual polish while preserving educational value.

---

## Implementation Steps

### Step 1: Add Deduplication Logic to VocabMeaning Array Extension

**File:** `Packages/ViaVeredaCore/Sources/Models/VocabCard.swift`

Add a helper method to get unique display translations while preserving order:

```swift
extension Array where Element == VocabMeaning {
    /// Returns unique display translations while preserving order.
    /// Used for EN→PT prompts to avoid showing "tongue" twice.
    ///
    /// Example: ["tongue" (anatomy), "language" (linguistics), "tongue" (geography)]
    ///       → ["tongue", "language"]
    public var uniqueDisplayTranslations: [String] {
        var seen = Set<String>()
        return compactMap { meaning in
            let normalized = meaning.normalizedTranslation
            if seen.contains(normalized) {
                return nil
            }
            seen.insert(normalized)
            return meaning.displayEnglish
        }
    }
}
```

### Step 2: Create EnToPtPromptPillsView Component

**File:** `ViaVeredaApp/Sources/Features/Practice/EnToPtPromptPillsView.swift` (new file)

```swift
import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

/// Displays deduplicated English translations as horizontal glass pills for EN→PT prompts.
///
/// Shows all pills if ≤3 unique translations, otherwise shows first 2 + "N more..." expansion.
struct EnToPtPromptPillsView: View {
    @Environment(\.theme) var theme

    let translations: [String]

    /// Maximum pills to show before truncation
    private let maxVisible = 3

    @State private var isExpanded = false

    private var visibleTranslations: [String] {
        if translations.count <= maxVisible || isExpanded {
            return translations
        }
        return Array(translations.prefix(2))
    }

    private var hiddenCount: Int {
        translations.count > maxVisible && !isExpanded
            ? translations.count - 2
            : 0
    }

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(visibleTranslations, id: \.self) { translation in
                Text(translation)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(theme.text)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassTag()
                    .accessibilityIdentifier("enToPtPill-\(translation)")
            }

            if hiddenCount > 0 {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isExpanded = true
                    }
                } label: {
                    Text("+\(hiddenCount) more")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .glassTag()
                }
                .accessibilityIdentifier("enToPtExpandButton")
            }
        }
        .accessibilityIdentifier("enToPtPromptPills")
    }
}

#Preview("2 Meanings") {
    EnToPtPromptPillsView(translations: ["tongue", "language"])
        .padding()
        .background { BackgroundView() }
}

#Preview("4 Meanings - Truncated") {
    EnToPtPromptPillsView(translations: ["tongue", "language", "dialect", "speech"])
        .padding()
        .background { BackgroundView() }
}
```

### Step 3: Create EnToPtContextBreakdownView Component

**File:** `ViaVeredaApp/Sources/Features/Practice/EnToPtContextBreakdownView.swift` (new file)

```swift
import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

/// Shows context breakdown after answer reveal in EN→PT practice.
///
/// Displays each meaning with its context tag to help users learn
/// the different usages of the Portuguese word.
struct EnToPtContextBreakdownView: View {
    @Environment(\.theme) var theme

    let meanings: [VocabMeaning]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(meanings.enumerated()), id: \.offset) { index, meaning in
                HStack {
                    Text(meaning.context ?? "general")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(theme.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .glassTag()

                    Text(meaning.displayEnglish)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.text)

                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .accessibilityIdentifier("enToPtContextRow-\(index)")

                if index < meanings.count - 1 {
                    Divider()
                        .background(theme.secondaryText.opacity(0.2))
                }
            }
        }
        .background(theme.secondaryBackground.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityIdentifier("enToPtContextBreakdown")
    }
}

#Preview {
    EnToPtContextBreakdownView(meanings: [
        VocabMeaning(english: "tongue", cefrLevel: .a2, context: "anatomy"),
        VocabMeaning(english: "language", cefrLevel: .a2, context: "linguistics"),
        VocabMeaning(english: "tongue", cefrLevel: .b1, context: "geography")
    ])
    .padding()
    .background { BackgroundView() }
}
```

### Step 4: Move FlowLayout to ViaVeredaUI

**File:** `Packages/ViaVeredaUI/Sources/Components/FlowLayout.swift` (new file)

The `FlowLayout` already exists in `TenseTagsView.swift`. Extract it to ViaVeredaUI so it can be reused:

```swift
import SwiftUI

/// A layout that arranges views horizontally, wrapping to new lines when needed.
///
/// Usage:
/// ```swift
/// FlowLayout(spacing: 8) {
///     ForEach(items, id: \.self) { item in
///         Text(item)
///             .glassTag()
///     }
/// }
/// ```
public struct FlowLayout: Layout {
    public var spacing: CGFloat

    public init(spacing: CGFloat = 8) {
        self.spacing = spacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        layout(proposal: proposal, subviews: subviews).size
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let layoutResult = layout(proposal: proposal, subviews: subviews)

        for (index, subview) in subviews.enumerated() {
            let frame = layoutResult.frames[index]
            let origin = CGPoint(x: bounds.minX + frame.origin.x, y: bounds.minY + frame.origin.y)
            subview.place(at: origin, proposal: ProposedViewSize(width: frame.size.width, height: frame.size.height))
        }
    }

    private func layout(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
        guard !subviews.isEmpty else {
            return (.zero, [])
        }

        let maxWidth = proposal.width ?? .greatestFiniteMagnitude
        var frames: [CGRect] = []
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0
        var maxLineWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)

            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += lineHeight + spacing
                lineHeight = 0
            }

            let frame = CGRect(origin: CGPoint(x: currentX, y: currentY), size: size)
            frames.append(frame)

            currentX += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            maxLineWidth = max(maxLineWidth, currentX - spacing)
        }

        let totalHeight = currentY + lineHeight
        return (CGSize(width: maxLineWidth, height: totalHeight), frames)
    }
}
```

Then update `TenseTagsView.swift` to import from ViaVeredaUI and remove the local definition.

### Step 5: Update VocabPromptView to Use Pills for EN-to-PT

**File:** `ViaVeredaApp/Sources/Features/Practice/VocabCardView.swift`

Modify `VocabPromptView` to render pills instead of text for EN-to-PT direction:

```swift
// In VocabPromptView body, replace the Text(promptText) with:
var body: some View {
    VStack(spacing: 16) {
        // Prompt word (different display for each direction)
        switch direction {
        case .ptToEn:
            Text(promptText)
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(theme.text)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("vocabPortugueseWord")
        case .enToPt:
            // NEW: Use pills for EN→PT
            EnToPtPromptPillsView(translations: uniqueTranslations)
                .accessibilityIdentifier("vocabEnglishWord")
        }

        // ... rest of view
    }
}
```

This requires passing `uniqueTranslations: [String]` to `VocabPromptView` instead of `promptText` for EN-to-PT.

### Step 6: Update VocabCardView to Pass Unique Translations

**File:** `ViaVeredaApp/Sources/Features/Practice/VocabCardView.swift`

Add computed property and update view:

```swift
/// Unique English translations for EN→PT display
private var uniqueEnglishTranslations: [String] {
    card.meanings.uniqueDisplayTranslations
}

// Update VocabPromptView call to pass translations
VocabPromptView(
    direction: direction,
    promptText: promptText,
    uniqueTranslations: uniqueEnglishTranslations,  // NEW
    hudState: hudState,
    // ...
)
```

### Step 7: Add Context Breakdown to Post-Reveal State

**File:** `ViaVeredaApp/Sources/Features/Practice/VocabCardView.swift`

In `VocabPromptView`, add context breakdown after the correct answer feedback for EN-to-PT:

```swift
// In correctFeedbackView, after showing userAnswer:
private var correctFeedbackView: some View {
    VStack(spacing: 12) {
        Text(userAnswer)
            .font(.title2.weight(.semibold))
            .foregroundStyle(theme.success)
            .accessibilityIdentifier("vocabAnswerCorrect")

        // NEW: Show context breakdown for EN→PT
        if direction == .enToPt && meanings.count > 1 {
            EnToPtContextBreakdownView(meanings: meanings)
        }

        // Show example for PT→EN only
        if direction == .ptToEn, let example = exampleSentence {
            VocabExampleSentenceView(example: example)
        }
    }
}
```

### Step 8: Add Unit Tests

**File:** `ViaVeredaApp/Tests/UnitTests/EnToPtPromptPillsViewTests.swift` (new file)

```swift
import XCTest
import SwiftUI
import ViewInspector
@testable import ViaVeredaCore
@testable import ViaVeredaApp
import ViaVeredaUI

/// Tests for EnToPtPromptPillsView component
final class EnToPtPromptPillsViewTests: XCTestCase {

    // MARK: - Deduplication Logic Tests

    func testUniqueDisplayTranslationsDeduplicates() {
        let meanings = [
            VocabMeaning(english: "tongue", cefrLevel: .a2, context: "anatomy"),
            VocabMeaning(english: "language", cefrLevel: .a2, context: "linguistics"),
            VocabMeaning(english: "tongue", cefrLevel: .b1, context: "geography")
        ]

        let unique = meanings.uniqueDisplayTranslations

        XCTAssertEqual(unique.count, 2, "Should have 2 unique translations")
        XCTAssertEqual(unique, ["tongue", "language"], "Should preserve order and deduplicate")
    }

    func testUniqueDisplayTranslationsIsCaseInsensitive() {
        let meanings = [
            VocabMeaning(english: "House", cefrLevel: .a1),
            VocabMeaning(english: "house", cefrLevel: .a1),
            VocabMeaning(english: "HOUSE", cefrLevel: .a1)
        ]

        let unique = meanings.uniqueDisplayTranslations

        XCTAssertEqual(unique.count, 1, "Case-insensitive deduplication")
        XCTAssertEqual(unique.first, "House", "Should preserve first occurrence's casing")
    }

    func testUniqueDisplayTranslationsPreservesOrder() {
        let meanings = [
            VocabMeaning(english: "alpha", cefrLevel: .a1),
            VocabMeaning(english: "beta", cefrLevel: .a1),
            VocabMeaning(english: "gamma", cefrLevel: .a1)
        ]

        let unique = meanings.uniqueDisplayTranslations

        XCTAssertEqual(unique, ["alpha", "beta", "gamma"], "Should preserve insertion order")
    }

    func testUniqueDisplayTranslationsStripsParentheticals() {
        let meanings = [
            VocabMeaning(english: "reins (for controlling a horse)", cefrLevel: .b1),
            VocabMeaning(english: "reins", cefrLevel: .b1)
        ]

        let unique = meanings.uniqueDisplayTranslations

        XCTAssertEqual(unique.count, 1, "Should deduplicate after stripping parentheticals")
        XCTAssertEqual(unique.first, "reins", "Should show clean version")
    }

    // MARK: - Pills View Tests

    func testPillsViewShowsAllWhenUnderThreshold() throws {
        let view = EnToPtPromptPillsView(translations: ["tongue", "language"])

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtPill-tongue"))
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtPill-language"))
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtExpandButton"),
            "Should not show expand button when under threshold"
        )
    }

    func testPillsViewShowsThreePillsWithoutTruncation() throws {
        let view = EnToPtPromptPillsView(translations: ["one", "two", "three"])

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtPill-one"))
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtPill-two"))
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtPill-three"))
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtExpandButton"),
            "Should not truncate at exactly 3 items"
        )
    }

    func testPillsViewTruncatesAtFourItems() throws {
        let view = EnToPtPromptPillsView(translations: ["one", "two", "three", "four"])

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtPill-one"))
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtPill-two"))
        XCTAssertThrowsError(
            try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtPill-three"),
            "Third pill should be hidden when truncated"
        )

        // Should show "+2 more" button
        let expandButton = try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtExpandButton")
        let buttonText = try expandButton.button().labelView().text().string()
        XCTAssertEqual(buttonText, "+2 more")
    }

    func testPillsContainerHasAccessibilityIdentifier() throws {
        let view = EnToPtPromptPillsView(translations: ["test"])

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtPromptPills"))
    }

    // MARK: - Context Breakdown Tests

    func testContextBreakdownShowsAllMeanings() throws {
        let meanings = [
            VocabMeaning(english: "tongue", cefrLevel: .a2, context: "anatomy"),
            VocabMeaning(english: "language", cefrLevel: .a2, context: "linguistics")
        ]

        let view = EnToPtContextBreakdownView(meanings: meanings)

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtContextRow-0"))
        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtContextRow-1"))
    }

    func testContextBreakdownHasContainerIdentifier() throws {
        let meanings = [VocabMeaning(english: "test", cefrLevel: .a1)]
        let view = EnToPtContextBreakdownView(meanings: meanings)

        XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtContextBreakdown"))
    }
}
```

### Step 9: Update VocabCardView Tests

**File:** `ViaVeredaApp/Tests/UnitTests/VocabCardViewTests.swift`

Add tests for the new EN-to-PT pill display:

```swift
// MARK: - EN→PT Pills Display Tests

func testEnToPtShowsPillsInsteadOfSlashSeparatedText() throws {
    let card = VocabCard(
        id: "lingua-001",
        baseWord: "lingua",
        gender: .feminine,
        cefrLevel: .a2,
        meanings: [
            VocabMeaning(english: "tongue", cefrLevel: .a2, context: "anatomy"),
            VocabMeaning(english: "language", cefrLevel: .a2, context: "linguistics")
        ]
    )
    let view = VocabCardView(
        card: card,
        direction: .enToPt,
        hudState: .typing,
        userAnswer: "",
        onSubmitAnswer: { _ in },
        onContinue: {}
    )

    // Should show pills container
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtPromptPills"))

    // Should show individual pills
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtPill-tongue"))
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtPill-language"))
}

func testEnToPtDeduplicatesDuplicateMeanings() throws {
    let card = VocabCard(
        id: "lingua-001",
        baseWord: "lingua",
        gender: .feminine,
        cefrLevel: .a2,
        meanings: [
            VocabMeaning(english: "tongue", cefrLevel: .a2, context: "anatomy"),
            VocabMeaning(english: "language", cefrLevel: .a2, context: "linguistics"),
            VocabMeaning(english: "tongue", cefrLevel: .b1, context: "geography")
        ]
    )
    let view = VocabCardView(
        card: card,
        direction: .enToPt,
        hudState: .typing,
        userAnswer: "",
        onSubmitAnswer: { _ in },
        onContinue: {}
    )

    // Should only show 2 pills (tongue deduplicated)
    let pills = try view.inspect().findAll(viewWithAccessibilityIdentifier: { $0.hasPrefix("enToPtPill-") })
    XCTAssertEqual(pills.count, 2, "Should deduplicate 'tongue' to show only 2 pills")
}

func testEnToPtShowsContextBreakdownAfterCorrectAnswer() throws {
    let card = VocabCard(
        id: "lingua-001",
        baseWord: "lingua",
        gender: .feminine,
        cefrLevel: .a2,
        meanings: [
            VocabMeaning(english: "tongue", cefrLevel: .a2, context: "anatomy"),
            VocabMeaning(english: "language", cefrLevel: .a2, context: "linguistics")
        ]
    )
    let view = VocabCardView(
        card: card,
        direction: .enToPt,
        hudState: .verified(isCorrect: true),
        userAnswer: "a lingua",
        onSubmitAnswer: { _ in },
        onContinue: {}
    )

    // Should show context breakdown
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtContextBreakdown"))
}

func testPtToEnStillShowsTextNotPills() throws {
    let card = VocabCard(
        id: "casa-001",
        baseWord: "casa",
        gender: .feminine,
        cefrLevel: .a1,
        meanings: [
            VocabMeaning(english: "house", cefrLevel: .a1),
            VocabMeaning(english: "home", cefrLevel: .a1)
        ]
    )
    let view = VocabCardView(
        card: card,
        direction: .ptToEn,
        hudState: .typing,
        userAnswer: "",
        onSubmitAnswer: { _ in },
        onContinue: {}
    )

    // PT→EN should show text, not pills
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "vocabPortugueseWord"))
    XCTAssertThrowsError(
        try view.inspect().find(viewWithAccessibilityIdentifier: "enToPtPromptPills"),
        "PT→EN should not show pills"
    )
}
```

---

## File Changes Summary

| Action | File Path |
|--------|-----------|
| **Modify** | `Packages/ViaVeredaCore/Sources/Models/VocabCard.swift` |
| **Create** | `Packages/ViaVeredaUI/Sources/Components/FlowLayout.swift` |
| **Modify** | `ViaVeredaApp/Sources/Features/Settings/TenseTagsView.swift` (remove local FlowLayout) |
| **Create** | `ViaVeredaApp/Sources/Features/Practice/EnToPtPromptPillsView.swift` |
| **Create** | `ViaVeredaApp/Sources/Features/Practice/EnToPtContextBreakdownView.swift` |
| **Modify** | `ViaVeredaApp/Sources/Features/Practice/VocabCardView.swift` |
| **Create** | `ViaVeredaApp/Tests/UnitTests/EnToPtPromptPillsViewTests.swift` |
| **Modify** | `ViaVeredaApp/Tests/UnitTests/VocabCardViewTests.swift` |

---

## Acceptance Criteria

1. **Visual:** EN-to-PT prompts display as horizontal glass pills, not slash-separated text
2. **Deduplication:** Duplicate translations like "tongue / tongue" appear only once
3. **Truncation:** 4+ meanings show first 2 pills + expandable "N more..." button
4. **Post-reveal:** After answering correctly, context breakdown shows all meanings with context tags
5. **PT-to-EN unchanged:** Portuguese-to-English direction still works identically
6. **Tests pass:** All existing tests continue to pass, new tests verify the feature
7. **Accessibility:** Pills have accessibility identifiers for UI testing

---

## Testing Commands

```bash
# Run ViaVeredaCore unit tests (deduplication logic)
swift test --package-path Packages/ViaVeredaCore 2>&1 | xcsift -f toon

# Run ViaVeredaUI unit tests (FlowLayout)
swift test --package-path Packages/ViaVeredaUI 2>&1 | xcsift -f toon

# Run app unit tests (ViewInspector tests)
xcodebuild test -workspace viavereda.xcworkspace -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 | xcsift -f toon

# Clean up simulators
xcrun simctl shutdown all && xcrun simctl delete unavailable
```

---

## Rollback Plan

If issues arise, the feature can be disabled by:

1. Reverting `VocabPromptView` to always use the text display
2. The deduplication logic in ViaVeredaCore is additive and doesn't break existing behavior

---

## Future Enhancements (Out of Scope)

- Tap context tag to show example sentence inline
- Animate pills appearing one-by-one
- Different pill colors for different context categories
- Per-context spaced repetition tracking
