# Unified Context List Redesign

**Feature**: Multi-meanings vocabulary card with unified context list
**Date**: 2026-01-21
**Status**: ✅ Implemented (commits a2e28b9, 086c250, baa8e92)

---

## Summary

Redesign the multi-context vocabulary practice UI to show ALL contexts in a single unified list, with the current context highlighted and expandable for results. This replaces the previous mini-indicators approach.

**Key changes:**
- Header shows: `[CEFR badge]  [progress symbols]  [context tag]`
- ALL contexts visible in a scrollable list (current, upcoming, completed)
- Current context row expands to show result details
- List collapses when keyboard is visible, showing only header + input

---

## Visual Design

### Normal View (No Keyboard)
```
┌─────────────────────────────────────┐
│ [B1]      ✓ ✓ ○ ○        [vehicles] │  ← header row
│                                     │
│              correr                 │  ← main word
│                                     │
│        👆 Tap for example           │  ← always visible
│                                     │
│  4 de 4 concluído                   │  ← list header
│  ┌─────────────────────────────────┐│
│  │ ● A1  vehicles      • • • • •   ││  ← CURRENT (highlighted)
│  │ ○ A1  general       • • • • •   ││  ← UPCOMING
│  │ ✓ B1  detail        lengthy     ││  ← COMPLETED correct
│  │ ✗ B1  progress      to go       ││  ← COMPLETED incorrect
│  └─────────────────────────────────┘│
│                                     │
│  ┌─────────────────────────────────┐│
│  │ Digite a tradução em inglês     ││  ← input field
│  └─────────────────────────────────┘│
│  [        Verificar         ]       │  ← action button
└─────────────────────────────────────┘
```

### With Keyboard (Collapsed Mode)
```
┌─────────────────────────────────────┐
│ [B1]      ✓ ✓ ○ ○        [vehicles] │  ← header stays
│              correr                 │
│                                     │
│        👆 Tap for example           │  ← stays visible
│  ┌─────────────────────────────────┐│
│  │ typing here...                  ││
│  └─────────────────────────────────┘│
│┌────────────────────────────────────┐│
││        KEYBOARD                    ││
│└────────────────────────────────────┘│
└─────────────────────────────────────┘
```

### Result State (Row Expanded)
```
│  ┌─────────────────────────────────┐│
│  │ ✓ A1  vehicles      to speed   ││  ← green tint background
│  │       ─────────────────────────││
│  │       O carro correu rápido... ││  ← example (if revealed)
│  └─────────────────────────────────┘│
│  │ ○ A1  general       • • • • •   ││
```

---

## Design Decisions

| Aspect | Decision |
|--------|----------|
| **Header layout** | `[CEFR]` left, `[✓ ✓ ○ ○]` center, `[context tag]` right |
| **Progress symbols** | No "X de Y" text, just symbols |
| **Symbol meanings** | ● = current, ○ = upcoming, ✓ = correct, ✗ = incorrect |
| **List order** | Current first → Upcoming (in order) → Completed (chronological) |
| **Current row** | Highlighted background (subtle primary tint) |
| **Result state** | Row expands to show details |
| **Correct result** | Green tint background on expanded row |
| **Incorrect result** | Neutral background; tap to reveal wrong answer with strikethrough |
| **Placeholder answer** | Fixed 5 dots: `• • • • •` (doesn't hint at length) |
| **Keyboard behavior** | List hides; header + "Tap for example" stay visible |
| **Keyboard animation** | Follow iOS best practices (smooth transition) |
| **Example reveal** | Shows below word (current behavior); auto-shows in result if was revealed |
| **Single context** | Same UI with one row for consistency |
| **5+ contexts** | Scrollable list |
| **Speak button** | Next to main word |
| **Haptics** | None (visual feedback only) |

---

## File to Modify

**Primary file:**
`ViaVeredaApp/Sources/Features/Practice/MultiContextVocabCardView.swift`

**Test file:**
`ViaVeredaApp/Tests/UnitTests/MultiContextVocabCardViewTests.swift`

**No changes needed to:** VocabPracticeSessionViewModel, ViaVeredaCore, ViaVeredaUI packages

---

## Current State (Before Implementation)

The current implementation has:
- `MultiContextHeaderView` - shows CEFR badge + "X de Y" progress
- `CurrentContextView` - shows context tag + blurred answer + tap for example
- `MiniProgressIndicators` - row of indicator pills at bottom (to be removed)
- `ContextProgressIndicator` - individual indicator with icon + label (to be removed)
- `BlurredAnswer` - blurred text that reveals (to be replaced)
- `ActiveContextCard` - wrapper for current context (to be removed)
- `CompletedContextsView` - vertical list shown only in complete state

---

## Implementation Steps

### Step 1: Create HeaderProgressSymbols Component

Create a new component that displays only progress symbols (no text).

**File:** `MultiContextVocabCardView.swift`

```swift
// MARK: - HeaderProgressSymbols

/// Displays progress as symbols only: ✓ ✓ ○ ○
struct HeaderProgressSymbols: View {
    @Environment(\.theme) var theme

    let contexts: [ContextMeaning]
    let completedContexts: [CompletedContext]
    let currentIndex: Int?

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(contexts.enumerated()), id: \.element.id) { index, _ in
                Image(systemName: symbolName(for: index))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(symbolColor(for: index))
            }
        }
        .accessibilityIdentifier("headerProgressSymbols")
    }

    private func symbolName(for index: Int) -> String {
        if let completed = completedContexts.first(where: { $0.id == "\(index)" }) {
            return completed.isCorrect ? "checkmark" : "xmark"
        }
        return index == currentIndex ? "circle.fill" : "circle"
    }

    private func symbolColor(for index: Int) -> Color {
        if let completed = completedContexts.first(where: { $0.id == "\(index)" }) {
            return completed.isCorrect ? theme.success : theme.error
        }
        return index == currentIndex ? theme.primary : theme.secondaryText.opacity(0.5)
    }
}
```

---

### Step 2: Create ContextTagBadge Component

Small badge showing the current context name for the header.

```swift
// MARK: - ContextTagBadge

/// Small context tag badge for header display.
struct ContextTagBadge: View {
    @Environment(\.theme) var theme

    let context: String

    var body: some View {
        Text(context)
            .font(.caption.weight(.medium))
            .foregroundStyle(theme.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(theme.primary.opacity(0.1))
            .clipShape(Capsule())
            .accessibilityIdentifier("contextTagBadge")
    }
}
```

---

### Step 3: Restructure MultiContextHeaderView

Update the header to show: `[CEFR]  [symbols]  [context tag]`

**Modify existing `MultiContextHeaderView`:**

```swift
struct MultiContextHeaderView: View {
    @Environment(\.theme) var theme

    let cefrLevel: CEFRLevel
    let contexts: [ContextMeaning]
    let completedContexts: [CompletedContext]
    let currentIndex: Int?

    private var currentContext: ContextMeaning? {
        guard let index = currentIndex, index < contexts.count else { return nil }
        return contexts[index]
    }

    var body: some View {
        HStack {
            // Left: CEFR badge
            CEFRBadge(level: cefrLevel)

            Spacer()

            // Center: Progress symbols
            HeaderProgressSymbols(
                contexts: contexts,
                completedContexts: completedContexts,
                currentIndex: currentIndex
            )

            Spacer()

            // Right: Current context tag
            if let context = currentContext {
                ContextTagBadge(context: context.context)
            }
        }
        .accessibilityIdentifier("multiContextHeader")
    }
}
```

---

### Step 4: Create PlaceholderAnswer Component

Fixed-length dots for unanswered contexts.

```swift
// MARK: - PlaceholderAnswer

/// Stylish placeholder dots for unanswered contexts.
struct PlaceholderAnswer: View {
    @Environment(\.theme) var theme

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<5, id: \.self) { _ in
                Circle()
                    .fill(theme.secondaryText.opacity(0.3))
                    .frame(width: 6, height: 6)
            }
        }
        .accessibilityIdentifier("placeholderAnswer")
    }
}
```

---

### Step 5: Create UnifiedContextRow Component

Individual row in the unified list with expand/collapse capability.

```swift
// MARK: - UnifiedContextRow

/// A single row in the unified context list.
struct UnifiedContextRow: View {
    @Environment(\.theme) var theme
    @State private var showingWrongAnswer = false

    let context: ContextMeaning
    let index: Int
    let completedContext: CompletedContext?
    let isCurrent: Bool
    let isExpanded: Bool
    let showExample: Bool

    private var statusIcon: String {
        if let completed = completedContext {
            return completed.isCorrect ? "checkmark" : "xmark"
        }
        return isCurrent ? "circle.fill" : "circle"
    }

    private var statusColor: Color {
        if let completed = completedContext {
            return completed.isCorrect ? theme.success : theme.error
        }
        return isCurrent ? theme.primary : theme.secondaryText.opacity(0.5)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Main row content
            HStack(spacing: 8) {
                // Status icon
                Image(systemName: statusIcon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(statusColor)
                    .frame(width: 20)

                // CEFR badge
                CEFRBadge(level: context.cefrLevel)

                // Context name
                Text(context.context)
                    .font(.subheadline)
                    .foregroundStyle(theme.primaryText)
                    .lineLimit(1)

                Spacer()

                // Answer (placeholder or revealed)
                if let completed = completedContext {
                    if showingWrongAnswer && !completed.isCorrect {
                        Text(completed.userAnswer)
                            .font(.subheadline)
                            .strikethrough()
                            .foregroundStyle(theme.error)
                    } else {
                        Text(completed.displayCorrectAnswer)
                            .font(.subheadline)
                            .foregroundStyle(completed.isCorrect ? theme.success : theme.primaryText)
                    }
                } else {
                    PlaceholderAnswer()
                }
            }

            // Expanded content (when showing result)
            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    // Example sentence (if was revealed)
                    if showExample, let example = context.example {
                        Text(example)
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)
                            .italic()
                    }

                    // Tap to see wrong answer
                    if let completed = completedContext, !completed.isCorrect, !showingWrongAnswer {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                showingWrongAnswer = true
                            }
                        } label: {
                            Text("Tap to see your answer")
                                .font(.caption)
                                .foregroundStyle(theme.secondaryText.opacity(0.7))
                        }
                    }
                }
                .padding(.leading, 28)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(rowBackground)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .animation(.easeInOut(duration: 0.2), value: isExpanded)
        .animation(.easeInOut(duration: 0.2), value: showingWrongAnswer)
        .accessibilityIdentifier("unifiedContextRow-\(index)")
    }

    @ViewBuilder
    private var rowBackground: some View {
        if isCurrent && !isExpanded {
            // Current row: highlighted
            theme.primary.opacity(0.1)
        } else if isExpanded, let completed = completedContext, completed.isCorrect {
            // Correct result: green tint
            theme.success.opacity(0.1)
        } else {
            // Default
            theme.secondaryBackground.opacity(0.5)
        }
    }
}
```

---

### Step 6: Create UnifiedContextList Component

Container showing all contexts in sorted order.

```swift
// MARK: - UnifiedContextList

/// Shows all contexts in a unified scrollable list.
struct UnifiedContextList: View {
    @Environment(\.theme) var theme

    let contexts: [ContextMeaning]
    let completedContexts: [CompletedContext]
    let currentIndex: Int?
    let state: MultiContextState
    let isExampleRevealed: Bool

    /// Sorted: current first, then upcoming (in order), then completed (chronologically)
    private var sortedContextIndices: [Int] {
        var result: [Int] = []

        // 1. Current context first
        if let current = currentIndex {
            result.append(current)
        }

        // 2. Upcoming contexts (in original order, not yet answered)
        for index in contexts.indices {
            let isCompleted = completedContexts.contains { $0.id == "\(index)" }
            if index != currentIndex && !isCompleted {
                result.append(index)
            }
        }

        // 3. Completed contexts (in order they were answered)
        for completed in completedContexts {
            if let index = Int(completed.id), index != currentIndex {
                result.append(index)
            }
        }

        return result
    }

    private var completedCount: Int {
        completedContexts.count
    }

    private func isRowExpanded(_ index: Int) -> Bool {
        guard index == currentIndex else { return false }
        if case .showingResult = state { return true }
        return false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // List header
            Text("\(completedCount) de \(contexts.count) concluído")
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)

            // Context rows
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(sortedContextIndices, id: \.self) { index in
                        UnifiedContextRow(
                            context: contexts[index],
                            index: index,
                            completedContext: completedContexts.first { $0.id == "\(index)" },
                            isCurrent: index == currentIndex,
                            isExpanded: isRowExpanded(index),
                            showExample: isExampleRevealed && index == currentIndex
                        )
                    }
                }
            }
        }
        .accessibilityIdentifier("unifiedContextList")
    }
}
```

---

### Step 7: Add Keyboard Visibility Detection

Add state and observers for keyboard visibility.

**In `MultiContextVocabCardView`, add:**

```swift
@State private var isKeyboardVisible = false

// Add to body modifiers:
.onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
    withAnimation(.easeInOut(duration: 0.25)) {
        isKeyboardVisible = true
    }
}
.onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
    withAnimation(.easeInOut(duration: 0.25)) {
        isKeyboardVisible = false
    }
}
```

---

### Step 8: Refactor Main Body Structure

Restructure `MultiContextVocabCardView.body` to use the new components.

```swift
var body: some View {
    VStack(spacing: 16) {
        // Header with symbols and context tag
        MultiContextHeaderView(
            cefrLevel: cefrLevel,
            contexts: contexts,
            completedContexts: completedContexts,
            currentIndex: currentContextIndex
        )

        // Main word display
        Text(word)
            .font(.largeTitle.bold())
            .foregroundStyle(theme.primaryText)

        // Tap for example (always visible)
        if let currentContext = currentContext {
            TapForExampleButton(
                isRevealed: revealedExampleIndex == currentContextIndex,
                onTap: { revealedExampleIndex = currentContextIndex }
            )

            // Example sentence (when revealed)
            if revealedExampleIndex == currentContextIndex,
               let example = currentContext.example {
                Text(example)
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)
                    .italic()
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
        }

        // Unified context list (hidden when keyboard visible)
        if !isKeyboardVisible {
            switch state {
            case .typing, .showingResult:
                UnifiedContextList(
                    contexts: contexts,
                    completedContexts: completedContexts,
                    currentIndex: currentContextIndex,
                    state: state,
                    isExampleRevealed: revealedExampleIndex == currentContextIndex
                )

            case .complete(let allCorrect):
                CompletionSummaryView(
                    completedContexts: completedContexts,
                    allCorrect: allCorrect
                )
            }
        }

        Spacer(minLength: isKeyboardVisible ? 8 : 16)

        // Input field (typing state only)
        if case .typing = state {
            TextField("Digite a tradução em inglês", text: $inputText)
                .textFieldStyle(.roundedBorder)
                .focused($isInputFocused)
                .onSubmit { submitAnswer() }
                .accessibilityIdentifier("translationInput")
        }

        // Action button
        MultiContextActionButton(
            state: state,
            isInputEmpty: inputText.isEmpty,
            onAction: {
                switch state {
                case .typing:
                    submitAnswer()
                case .showingResult, .complete:
                    handleContinue()
                }
            }
        )
    }
    .padding()
    .background { BackgroundView() }
    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
        withAnimation(.easeInOut(duration: 0.25)) {
            isKeyboardVisible = true
        }
    }
    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
        withAnimation(.easeInOut(duration: 0.25)) {
            isKeyboardVisible = false
        }
    }
}
```

---

### Step 9: Remove Deprecated Components

Remove or deprecate these components that are no longer needed:

1. **Remove `MiniProgressIndicators`** - replaced by `HeaderProgressSymbols`
2. **Remove `ContextProgressIndicator`** - no longer needed
3. **Remove `BlurredAnswer`** - replaced by `PlaceholderAnswer`
4. **Remove `ActiveContextCard`** - no longer needed
5. **Refactor `CurrentContextView`** - may still be partially used or can be removed

**Keep:**
- `CompletedContextsView` - still used in `.complete` state
- `CompletionSummaryView` - still used for final summary
- `MultiContextActionButton` - still used
- `CEFRBadge` - still used

---

### Step 10: Update Tests

Update test file to verify new behavior.

**New tests to add:**

```swift
// MARK: - Unified Context List Tests

func testHeaderShowsProgressSymbols() throws {
    let view = createTestView(state: .typing(contextIndex: 0))
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "headerProgressSymbols"))
}

func testHeaderShowsContextTagBadge() throws {
    let view = createTestView(state: .typing(contextIndex: 0))
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "contextTagBadge"))
}

func testUnifiedListShowsAllContexts() throws {
    let contexts = createTestContexts() // 3 contexts
    let view = createTestView(state: .typing(contextIndex: 0), contexts: contexts)

    // Should find all 3 rows
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "unifiedContextRow-0"))
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "unifiedContextRow-1"))
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "unifiedContextRow-2"))
}

func testPlaceholderAnswerShownForUnanswered() throws {
    let view = createTestView(state: .typing(contextIndex: 0), completedContexts: [])
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "placeholderAnswer"))
}

func testCurrentRowHasHighlightedBackground() throws {
    // Test that current row has primary.opacity(0.1) background
}

func testRowExpandsOnShowingResult() throws {
    let view = createTestView(state: .showingResult(contextIndex: 0, isCorrect: true))
    // Verify expanded content is visible
}

func testListHiddenWhenKeyboardVisible() throws {
    // This requires simulating keyboard - may need manual testing
}
```

**Tests to remove/update:**
- Remove tests for `MiniProgressIndicators`
- Remove tests for `ContextProgressIndicator`
- Remove tests for `BlurredAnswer`
- Update any tests that reference removed components

---

## Verification

### Build Commands
```bash
# Build
xcodebuild build -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 | xcsift -f toon

# Test
xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 | xcsift -f toon
```

### Manual Testing Checklist

1. **Header**: Shows `[CEFR] [symbols] [context tag]` with correct states
2. **Progress symbols**: ● for current, ○ for upcoming, ✓/✗ for completed
3. **Unified list**: All contexts visible, sorted correctly (current → upcoming → completed)
4. **Current row**: Has highlighted background
5. **Placeholder**: Unanswered contexts show 5 dots
6. **Result expand**: Row expands with green tint (correct) or neutral (incorrect)
7. **Tap wrong answer**: Tapping incorrect row reveals strikethrough wrong answer
8. **Example**: Shows if was revealed before submitting
9. **Keyboard collapse**: List hides smoothly, header + "Tap for example" stay
10. **Continue flow**: Row collapses, list reorders, new current highlighted
11. **Single context**: Same UI with one row
12. **5+ contexts**: List scrolls

---

## Risks and Mitigations

| Risk | Mitigation |
|------|------------|
| Keyboard detection timing | Use `keyboardWillShow/Hide` not `didShow/Hide` |
| List reorder animation | Use `withAnimation` wrapper on state changes |
| Row expand/collapse glitches | Keep animation duration short (0.2s) |
| Sorted indices computation | Cache in computed property, avoid recalc in ForEach |

---

## Out of Scope

- Custom keyboard avoidance (use SwiftUI default)
- Haptic feedback
- Speak button repositioning (later enhancement)
- ViaVeredaUI package extraction

---

## Post-Implementation Refinements

After initial implementation, the following refinements were made based on user testing feedback.

### Step 11: Route Single-Meaning Vocab to Unified UI

**Problem:** Single-meaning vocabulary cards were using the legacy `VocabCardView` instead of the new unified `MultiContextVocabCardView`.

**File:** `VocabPracticeSessionViewModel.swift`

**Change:** Modified `startMultiContextForCard()` to always use the multi-context flow regardless of context count:

```swift
// Before:
if currentContexts.count > 1 {
    state = .multiContextAnswering(card: card, direction: direction, contextIndex: 0)
} else {
    state = .answering
}

// After:
// Always use multi-context flow for unified UI consistency
state = .multiContextAnswering(card: card, direction: direction, contextIndex: 0)
```

**Result:** All vocabulary cards (single and multi-meaning) now use the same unified UI.

---

### Step 12: Move Progress Symbols to Separate Row

**Problem:** Progress symbols were off-center when the context tag had different widths.

**Before:**
```
[CEFR]  Spacer  [● ○]  Spacer  [long context tag]
                 ↑ off-center
```

**After:**
```
[CEFR]                    [context tag]   ← Row 1
              [● ○]                       ← Row 2 (centered)
```

**File:** `MultiContextVocabCardView.swift` - `MultiContextHeaderView`

**Change:** Restructured from single `HStack` to `VStack` with two rows:

```swift
var body: some View {
    VStack(spacing: 8) {
        // Top row: CEFR badge + context tag
        HStack {
            Text(cefrLevel.rawValue.uppercased())
                // ... CEFR badge styling
            Spacer()
            if let context = currentContext {
                ContextTagBadge(context: context.context)
            }
        }

        // Second row: Progress symbols (always centered)
        HeaderProgressSymbols(
            contexts: contexts,
            completedContexts: completedContexts,
            currentIndex: currentIndex
        )
    }
    .accessibilityIdentifier("multiContextHeader")
}
```

---

### Step 13: Remove Example Sentence from Row Expansion

**Problem:** The example sentence was shown in the expanded row, but it's already available via "Tap for example" above the list. This was redundant.

**File:** `MultiContextVocabCardView.swift` - `UnifiedContextRow`

**Changes:**
1. Removed `showExample` parameter from `UnifiedContextRow`
2. Removed example sentence display from expanded content
3. Removed `isExampleRevealed` parameter from `UnifiedContextList`

**Result:** Rows are simpler and the example is only shown via the dedicated "Tap for example" feature above the list.

---

### Step 14: Add Toggle for Wrong/Correct Answer

**Problem:** Tapping an incorrect row showed the wrong answer but wouldn't toggle back to show the correct answer.

**File:** `MultiContextVocabCardView.swift` - `UnifiedContextRow`

**Changes:**
1. Removed the "Tap to see your answer" button
2. Removed `isExpanded` parameter (no longer needed)
3. Made entire row tappable via `onTapGesture`
4. Tapping toggles `showingWrongAnswer` state

```swift
var body: some View {
    HStack(spacing: 8) {
        // ... row content
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 10)
    .background(rowBackground)
    .clipShape(RoundedRectangle(cornerRadius: 10))
    .contentShape(Rectangle()) // Make entire area tappable
    .onTapGesture {
        // Toggle between wrong and correct answer for incorrect results
        if let completed = completedContext, !completed.isCorrect {
            withAnimation(.easeInOut(duration: 0.2)) {
                showingWrongAnswer.toggle()
            }
        }
    }
    .accessibilityIdentifier("unifiedContextRow-\(index)")
}
```

**Result:** Users can tap incorrect rows to toggle between viewing their wrong answer (strikethrough) and the correct answer.

---

### Step 15: Skip Celebration Screen After Card Completion

**Problem:** After answering all contexts for a vocabulary card, a separate "Concluído" (completed) celebration screen was shown. This was redundant since the unified list already displays all correct/incorrect answers.

**File:** `VocabPracticeSessionViewModel.swift` - `continueMultiContext()`

**Previous flow:**
1. User answers last context → `.multiContextShowingResult`
2. User taps "Continuar" → `.multiContextComplete` (shows celebration screen)
3. User taps "Finalizar" → records results, advances to next card

**New flow:**
1. User answers last context → `.multiContextShowingResult`
2. User taps "Continuar" → records results, advances to next card

**Change:**
```swift
private func continueMultiContext(card: VocabCard, direction: VocabReviewDirection, contextIndex: Int) async {
    let nextIndex = contextIndex + 1

    if nextIndex < currentContexts.count {
        // More contexts to test
        currentUserAnswer = ""
        self.state = .multiContextAnswering(card: card, direction: direction, contextIndex: nextIndex)
    } else {
        // All contexts completed - record results and advance to next card
        await recordMultiContextResults(for: card)

        guard let sessionState = sessionState else { return }
        let newState = sessionCoordinator.advanceToNext(state: sessionState)
        self.sessionState = newState

        if newState.phase == .complete {
            self.state = .completed
            Task { await saveSessionResults() }
        } else if let nextCard = newState.currentCard {
            startMultiContextForCard(nextCard)
        }
    }
}
```

**Result:** More streamlined flow - users see results in the unified list and immediately advance to the next card.

---

## Final Design Decisions (Updated)

| Aspect | Final Decision |
|--------|----------------|
| **Header layout** | Two rows: `[CEFR] + [context tag]` on top, `[symbols]` centered below |
| **Progress symbols** | Centered on own row, no text |
| **Single-meaning vocab** | Uses same unified UI (one row in list) |
| **Row expansion** | No expansion; rows are flat |
| **Example sentence** | Only via "Tap for example" above list, not in rows |
| **Wrong answer toggle** | Tap entire row to toggle between wrong/correct display |
| **Routing** | All vocab cards → `MultiContextVocabCardView` |
| **Celebration screen** | Removed - unified list shows results, then advances directly |
