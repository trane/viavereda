# [DEPRECATED] Option C: Card Flip/Transform in Place Implementation Plan

> **DEPRECATED**: This plan has been superseded by `docs/plans/2026-01-21-unified-context-list-redesign.md`
>
> The mini-indicators approach was replaced with a unified context list design based on user feedback.
> Steps 1-10 were partially implemented but are being replaced. See the new plan for current implementation.

**Feature**: Unified Multi-Meanings Card UI with focused single-card experience
**Design Doc**: `docs/ideas/2026-01-21-unified-meanings-card.md` (Option C)

---

## Summary

Replace the current vertical list layout with a focused single-card experience:
- Large centered card for current question with **blurred answer**
- **Mini progress indicators** at bottom showing completed (✓/✗) and upcoming (○) contexts
- **Shrink animation** when continuing: current card shrinks to join indicator row
- **Expand animation** on completion: indicators expand to full review list

---

## Assumptions

1. **iOS 17+ only** - No need for backwards compatibility; can use modern SwiftUI APIs
2. **PT→EN is primary direction** - EN→PT uses same UI but with single context (already handled)
3. **Max 5 contexts typical** - Mini indicators can fit horizontally; no need for scrolling indicators
4. **No ViewModel changes** - Existing state machine (`typing → showingResult → complete`) is sufficient
5. **Keyboard dismissal before animation** - Acceptable UX to dismiss keyboard before shrink animation
6. **ViewInspector limitations** - Animations cannot be unit tested; will rely on manual testing + static state tests

---

## Files to Modify

| File | Changes |
|------|---------|
| `ViaVeredaApp/Sources/Features/Practice/MultiContextVocabCardView.swift` | Add @Namespace, refactor view hierarchy, add 4 new components |
| `ViaVeredaApp/Tests/UnitTests/MultiContextVocabCardViewTests.swift` | Add ~12 new tests for indicators and blur states |

**No changes to**: VocabPracticeSessionViewModel, ViaVeredaCore, ViaVeredaUI

---

## Implementation Steps

### Step 1: Add Mini Progress Indicators (No Animation Yet)

**New components in `MultiContextVocabCardView.swift`**:

```swift
// 1. ContextProgressIndicator - Single indicator pill
struct ContextProgressIndicator: View {
    @Environment(\.theme) var theme

    let context: ContextMeaning
    let completedContext: CompletedContext?  // nil = upcoming
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: iconName)
                .font(.caption2)
                .foregroundStyle(iconColor)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(theme.secondaryBackground.opacity(0.5))
        .clipShape(Capsule())
        .accessibilityIdentifier("contextIndicator-\(context.id)")
    }
}

// 2. MiniProgressIndicators - Row of indicators
struct MiniProgressIndicators: View {
    let contexts: [ContextMeaning]
    let completedContexts: [CompletedContext]
    let currentIndex: Int?

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(contexts.enumerated()), id: \.element.id) { ... }
        }
        .accessibilityIdentifier("miniProgressIndicators")
    }
}
```

**Integration**: Add below `Spacer(minLength: 16)` in `MultiContextVocabCardView.body`, visible only in `.typing` and `.showingResult` states.

### Step 2: Add Blur Effect for Answer

**New component**:

```swift
struct BlurredAnswer: View {
    @Environment(\.theme) var theme

    let answer: String
    let isRevealed: Bool

    var body: some View {
        Text(answer)
            .font(.title3.weight(.medium))
            .foregroundStyle(isRevealed ? theme.success : theme.secondaryText)
            .blur(radius: isRevealed ? 0 : 8)
            .animation(.easeInOut(duration: 0.2), value: isRevealed)
            .accessibilityHidden(!isRevealed)  // Hide blurred text from VoiceOver
            .accessibilityIdentifier(isRevealed ? "revealedAnswer" : "blurredAnswer")
    }
}
```

**Integration**: Replace current answer display in `CurrentContextView` with `BlurredAnswer`.

### Step 3: Refactor View Structure for Animation

**Add namespace at top of `MultiContextVocabCardView`**:

```swift
@Namespace private var animation
```

**Extract `ActiveContextCard`**: Consolidate current context display + input into single component.

**Modify body structure**:

```swift
var body: some View {
    VStack(spacing: 16) {
        // Header (unchanged)
        MultiContextHeaderView(...)

        // Main word display (unchanged)
        WordDisplayView(...)

        // Content area - switches between active card and completion
        switch state {
        case .typing, .showingResult:
            ActiveContextCard(...)
                .matchedGeometryEffect(id: "activeCard", in: animation)

        case .complete:
            CompletionSummaryView(...)
                .transition(.opacity)
        }

        Spacer(minLength: 16)

        // Mini indicators (hidden in complete state)
        if case .complete = state {
            // Hidden
        } else {
            MiniProgressIndicators(...)
        }

        // Input + Button (unchanged logic)
        ...
    }
}
```

### Step 4: Add matchedGeometryEffect for Shrink Animation

**Wire geometry IDs**:

```swift
// In ActiveContextCard
.matchedGeometryEffect(id: currentContext.id, in: namespace, isSource: true)

// In ContextProgressIndicator (when not current)
.matchedGeometryEffect(id: context.id, in: namespace, isSource: false)
```

**Animation trigger** in `onChange(of: state)`:

```swift
.onChange(of: state) { _, newState in
    switch newState {
    case .typing:
        withAnimation(.spring(duration: 0.3)) {
            inputText = ""
        }
        isInputFocused = true
    // ... existing logic
    }
}
```

### Step 5: Handle Keyboard + Animation Coordination

**Dismiss keyboard before animation** in `onContinue`:

```swift
// In MultiContextVocabCardView
private func handleContinue() {
    isInputFocused = false  // Dismiss keyboard

    // Small delay to let keyboard dismiss before animation
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
        onContinue()
    }
}
```

### Step 6: Add Tests

**New tests in `MultiContextVocabCardViewTests.swift`**:

```swift
// MARK: - Option C: Indicator and Blur Tests

func testMiniProgressIndicatorsShownInTypingState() throws {
    let view = MultiContextVocabCardView(state: .typing(contextIndex: 0), ...)
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "miniProgressIndicators"))
}

func testMiniProgressIndicatorsHiddenInCompleteState() throws {
    let view = MultiContextVocabCardView(state: .complete(allCorrect: true), ...)
    XCTAssertThrowsError(try view.inspect().find(viewWithAccessibilityIdentifier: "miniProgressIndicators"))
}

func testBlurredAnswerShownInTypingState() throws {
    let view = ... state: .typing ...
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "blurredAnswer"))
}

func testRevealedAnswerShownInResultState() throws {
    let view = ... state: .showingResult ...
    XCTAssertNoThrow(try view.inspect().find(viewWithAccessibilityIdentifier: "revealedAnswer"))
}

func testIndicatorShowsCorrectIcon() throws {
    // Completed + correct → checkmark.circle.fill
}

func testIndicatorShowsIncorrectIcon() throws {
    // Completed + incorrect → xmark.circle.fill
}

func testIndicatorShowsUpcomingIcon() throws {
    // Not completed, not current → circle
}

func testIndicatorShowsCurrentIcon() throws {
    // Current → circle.fill
}

func testBlurredAnswerHiddenFromVoiceOver() throws {
    // Verify accessibilityHidden when not revealed
}

func testIndicatorCountMatchesContextCount() throws {
    // 3 contexts → 3 indicators
}

func testCompletedContextsAreaHiddenInTypingStateWithIndicators() throws {
    // Old CompletedContextsView should be hidden when using indicators
}
```

---

## Animation Parameters

| Animation | Type | Duration | Notes |
|-----------|------|----------|-------|
| Blur reveal | `.easeInOut` | 0.2s | Matches existing reveal animations |
| Card shrink | `.spring` | 0.3s | Slightly longer for hero effect |
| Indicator appearance | `.spring` | 0.2s | Matches existing state transitions |
| Keyboard dismiss delay | N/A | 0.1s | Before shrink animation starts |

---

## Verification

### Automated Tests
```bash
swift test --package-path Packages/ViaVeredaCore 2>&1 | xcsift -f toon
xcodebuild test -scheme ViaVeredaApp -destination 'platform=iOS Simulator,name=iPhone 14 Pro' 2>&1 | xcsift -f toon
```

### Manual Testing Checklist

1. **Blur effect**: In typing state, answer text should be blurred and unreadable
2. **Blur reveal**: On result, answer smoothly de-blurs with correct color (green/red)
3. **Mini indicators**: Show at bottom during typing/result, correct icons for each state
4. **Shrink animation**: When tapping Continue, current card shrinks toward indicator row
5. **Expand on complete**: When all contexts done, indicators expand to review list
6. **Keyboard handling**: Keyboard dismisses before shrink animation (no visual conflict)
7. **VoiceOver**: Blurred answer not announced; revealed answer is announced
8. **5+ contexts**: Indicators fit horizontally without overflow (if applicable)

---

## Risks and Mitigations

| Risk | Mitigation |
|------|------------|
| `matchedGeometryEffect` glitches with different container hierarchies | Keep source and destination in same VStack; test on device |
| Keyboard animation conflicts | 100ms delay before card animation; dismiss keyboard first |
| Mini indicators overflow horizontally | Use dots-only mode (no text) for 5+ contexts; test with max contexts |
| ViewInspector can't test `@Namespace` | Test static states; manual verification for animations |

---

## Bug Fix Steps (Post-Implementation)

The following steps address UI discrepancies discovered during visual testing:

### Step 7: Remove CompletedContextsView from typing/result states

**Problem**: The old vertical `CompletedContextsView` (showing "Concluído" header) still appears during typing state, conflicting with Option C's mini-indicator design.

**Location**: `MultiContextVocabCardView.swift` lines 183-186

**Current code** (to remove):
```swift
// Completed contexts area
if !completedContexts.isEmpty, case .typing = state {
    CompletedContextsView(completedContexts: completedContexts)
}
```

**Fix**: Delete this entire block. Option C uses mini indicators only during typing/result states. The `CompletedContextsView` should only appear within `CompletionSummaryView` in the `.complete` state.

### Step 8: Add context labels to ContextProgressIndicator

**Problem**: Indicators show only icons (●) without context labels. Option C design shows: `○ general    ○ gen./sport    ○ veh`

**Current**: Just an SF Symbol icon in a capsule
**Expected**: Icon + abbreviated context label

**Modify `ContextProgressIndicator`**:
```swift
var body: some View {
    HStack(spacing: 4) {
        Image(systemName: iconName)
            .font(.caption2)
            .foregroundStyle(iconColor)

        Text(abbreviatedContext)
            .font(.caption2)
            .foregroundStyle(theme.secondaryText)
            .lineLimit(1)
    }
    .padding(.horizontal, 8)
    .padding(.vertical, 4)
    .background(theme.secondaryBackground.opacity(0.5))
    .clipShape(Capsule())
    .accessibilityIdentifier("contextIndicator-\(context.id)")
}

private var abbreviatedContext: String {
    // Take first word or abbreviate long contexts
    let words = context.context.split(separator: " ")
    if let first = words.first {
        return String(first.prefix(8))  // Max 8 chars
    }
    return context.context.prefix(8).description
}
```

### Step 9: Improve blurred answer visibility

**Problem**: Blurred answer may not be prominent enough during typing state.

**Fixes**:
1. Increase font size from `.title3` to `.title2`
2. Reduce blur radius from 8 to 6 for better hint visibility
3. Add subtle background to make it stand out

**Modify `BlurredAnswer`**:
```swift
var body: some View {
    Text(answer)
        .font(.title2.weight(.medium))  // Larger
        .foregroundStyle(isRevealed ? theme.success : theme.secondaryText)
        .blur(radius: isRevealed ? 0 : 6)  // Slightly less blur
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(theme.secondaryBackground.opacity(isRevealed ? 0 : 0.3))
        )
        .animation(.easeInOut(duration: 0.2), value: isRevealed)
        .accessibilityHidden(!isRevealed)
        .accessibilityIdentifier(isRevealed ? "revealedAnswer" : "blurredAnswer")
}
```

### Step 10: Update tests for new behavior

**New/modified tests**:
```swift
func testCompletedContextsViewHiddenInTypingState() throws {
    // Verify CompletedContextsView does NOT appear during typing
    let view = MultiContextVocabCardView(
        state: .typing(contextIndex: 1),
        completedContexts: [createCompletedContext()],
        ...
    )
    XCTAssertThrowsError(
        try view.inspect().find(viewWithAccessibilityIdentifier: "completedContextsArea"),
        "CompletedContextsView should NOT appear in typing state with Option C"
    )
}

func testIndicatorShowsContextLabel() throws {
    // Verify indicator shows abbreviated context text
    let context = ContextMeaning(context: "basketball", ...)
    let view = ContextProgressIndicator(context: context, ...)
    let texts = try view.inspect().findAll(ViewType.Text.self)
    XCTAssertTrue(texts.count >= 1, "Should have context label text")
}
```

---

## Design Revision: Unified Context List (Steps 11-19)

Based on user feedback, the mini-indicators approach is replaced with a **Unified Context List** that shows ALL contexts in a single scrollable list.

### Design Summary

**Normal View (No Keyboard):**
```
┌─────────────────────────────────────┐
│ [B1]      ✓ ✓ ○ ○        [vehicles] │  ← header: CEFR + symbols + context tag
│                                     │
│              correr                 │
│                                     │
│        👆 Tap for example           │
│                                     │
│  4 de 4 concluído                   │  ← list header
│  ┌─────────────────────────────────┐│
│  │ ● A1  vehicles      • • • • •   ││  ← CURRENT (highlighted bg, expanded on result)
│  │ ○ A1  general       • • • • •   ││  ← UPCOMING (placeholder dots)
│  │ ✓ B1  detail        lengthy     ││  ← COMPLETED correct (green tint when expanded)
│  │ ✗ B1  progress      to go       ││  ← COMPLETED incorrect (tap to see wrong answer)
│  └─────────────────────────────────┘│
│                                     │
│  ┌─────────────────────────────────┐│
│  │ Digite a tradução em inglês     ││
│  └─────────────────────────────────┘│
│  [        Verificar         ]       │
└─────────────────────────────────────┘
```

**With Keyboard (Collapsed):**
```
┌─────────────────────────────────────┐
│ [B1]      ✓ ✓ ○ ○        [vehicles] │  ← same header (always visible)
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

### Design Decisions (from Interview)

| Aspect | Decision |
|--------|----------|
| **Result state** | Row expands to show more detail |
| **Current row** | Highlighted background (subtle tint) |
| **Incorrect display** | Show correct answer; tap to reveal wrong answer with strikethrough animation |
| **List transition** | Collapse + reorder when moving to next context |
| **Example reveal** | Below word (current behavior), inline |
| **Single context** | Same UI with one row for consistency |
| **Many contexts** | Scrollable list |
| **Keyboard animation** | Follow iOS 26 best practices |
| **Current symbol** | ● filled circle |
| **Placeholder** | Fixed length dots (• • • • •) |
| **Row collapse** | Follow iOS 26 best practices |
| **Result example** | Show if was revealed before submitting |
| **Correct styling** | Green tint background on expanded row |
| **Incorrect tint** | Neutral background (only icon is red) |
| **Speak button** | Next to word |
| **Haptics** | No haptics (visual feedback only) |

### List Order

1. **Current** (being answered) - ● filled circle, highlighted background
2. **Upcoming** (not yet answered, in order) - ○ empty circle
3. **Completed** (chronological order: first answered → last answered) - ✓ or ✗

---

### Step 11: Restructure Header Row

**Changes:**
1. Remove "X de Y" text from header
2. Add `HeaderProgressSymbols` component showing only symbols: `✓ ✓ ○ ○`
3. Move context tag from below word to header right side
4. Layout: `[CEFR]  [symbols]  [context tag]`

**New component:**
```swift
struct HeaderProgressSymbols: View {
    let contexts: [ContextMeaning]
    let completedContexts: [CompletedContext]
    let currentIndex: Int?

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(contexts.enumerated()), id: \.element.id) { index, context in
                Image(systemName: symbolName(for: index))
                    .font(.caption)
                    .foregroundStyle(symbolColor(for: index))
            }
        }
    }

    private func symbolName(for index: Int) -> String {
        if let completed = completedContexts.first(where: { $0.id == "\(index)" }) {
            return completed.isCorrect ? "checkmark" : "xmark"
        }
        return index == currentIndex ? "circle.fill" : "circle"
    }
}
```

**Modify `MultiContextHeaderView`:**
```swift
HStack {
    CEFRBadge(level: cefrLevel)

    Spacer()

    HeaderProgressSymbols(
        contexts: contexts,
        completedContexts: completedContexts,
        currentIndex: currentIndex
    )

    Spacer()

    ContextTagBadge(context: currentContext)  // NEW - moved from below word
}
```

---

### Step 12: Move "Tap for Example" Below Word

**Changes:**
1. Extract "Tap for example" from `CurrentContextView`
2. Position it directly below the main word display
3. Keep it visible in BOTH normal and keyboard-collapsed modes

**New position in body:**
```swift
// Main word display
WordDisplayView(word: word, direction: direction)

// Tap for example (always visible)
TapForExampleView(
    isRevealed: isExampleRevealed,
    onTap: { revealedExampleIndex = currentContextIndex }
)

// Example sentence (when revealed)
if isExampleRevealed, let example = currentContext?.example {
    ExampleSentenceView(example: example)
}
```

---

### Step 13: Create UnifiedContextList Component

**New component showing ALL contexts:**

```swift
struct UnifiedContextList: View {
    @Environment(\.theme) var theme

    let contexts: [ContextMeaning]
    let completedContexts: [CompletedContext]
    let currentIndex: Int?
    let state: MultiContextState
    let isExampleRevealed: Bool
    let onTapIncorrect: (Int) -> Void  // To reveal wrong answer

    /// Sorted contexts: current first, then upcoming (in order), then completed (chronologically)
    private var sortedContexts: [(index: Int, context: ContextMeaning)] {
        var result: [(Int, ContextMeaning)] = []

        // 1. Current context first
        if let current = currentIndex {
            result.append((current, contexts[current]))
        }

        // 2. Upcoming contexts (in order)
        for (index, context) in contexts.enumerated() {
            if index != currentIndex && !isCompleted(index) {
                result.append((index, context))
            }
        }

        // 3. Completed contexts (chronological - by completion order)
        let completedIndices = completedContexts.compactMap { Int($0.id) }
        for completedIndex in completedIndices {
            if completedIndex < contexts.count && completedIndex != currentIndex {
                result.append((completedIndex, contexts[completedIndex]))
            }
        }

        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // List header
            Text("\(contexts.count) de \(contexts.count) concluído")
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)
                .padding(.bottom, 8)

            // Scrollable list
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(sortedContexts, id: \.index) { index, context in
                        UnifiedContextRow(
                            context: context,
                            index: index,
                            completedContext: completedContexts.first { $0.id == "\(index)" },
                            isCurrent: index == currentIndex,
                            isExpanded: isRowExpanded(index),
                            showExample: isExampleRevealed && index == currentIndex,
                            onTapIncorrect: { onTapIncorrect(index) }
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

### Step 14: Create UnifiedContextRow Component

**Row showing individual context with expand/collapse:**

```swift
struct UnifiedContextRow: View {
    @Environment(\.theme) var theme
    @State private var showingWrongAnswer = false

    let context: ContextMeaning
    let index: Int
    let completedContext: CompletedContext?
    let isCurrent: Bool
    let isExpanded: Bool  // True when showing result
    let showExample: Bool
    let onTapIncorrect: () -> Void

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
            // Main row
            HStack {
                Image(systemName: statusIcon)
                    .foregroundStyle(statusColor)
                    .frame(width: 24)

                CEFRBadge(level: context.cefrLevel)

                Text(context.context)
                    .font(.subheadline)
                    .foregroundStyle(theme.primaryText)

                Spacer()

                // Answer (placeholder or revealed)
                answerView
            }

            // Expanded content (result state)
            if isExpanded {
                expandedContent
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(rowBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .animation(.easeInOut(duration: 0.2), value: isExpanded)
        .animation(.easeInOut(duration: 0.2), value: showingWrongAnswer)
    }

    @ViewBuilder
    private var answerView: some View {
        if let completed = completedContext {
            // Revealed answer
            if showingWrongAnswer && !completed.isCorrect {
                // Show wrong answer with strikethrough
                Text(completed.userAnswer)
                    .strikethrough()
                    .foregroundStyle(theme.error)
            } else {
                Text(completed.displayCorrectAnswer)
                    .foregroundStyle(completed.isCorrect ? theme.success : theme.primaryText)
            }
        } else {
            // Placeholder dots
            PlaceholderAnswer()
        }
    }

    @ViewBuilder
    private var rowBackground: some View {
        if isCurrent {
            theme.primary.opacity(0.1)  // Highlighted background for current
        } else if isExpanded, let completed = completedContext, completed.isCorrect {
            theme.success.opacity(0.1)  // Green tint for correct result
        } else {
            theme.secondaryBackground.opacity(0.3)
        }
    }

    @ViewBuilder
    private var expandedContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Example sentence (if revealed)
            if showExample, let example = context.example {
                Text(example)
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
                    .italic()
            }

            // Tap to see wrong answer (for incorrect)
            if let completed = completedContext, !completed.isCorrect, !showingWrongAnswer {
                Button("Tap to see your answer") {
                    withAnimation {
                        showingWrongAnswer = true
                    }
                }
                .font(.caption)
                .foregroundStyle(theme.secondaryText)
            }
        }
        .padding(.leading, 36)  // Align with context text
    }
}
```

---

### Step 15: Create PlaceholderAnswer Component

**Stylish fixed-length dots:**

```swift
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

### Step 16: Implement Keyboard Detection

**Track keyboard visibility to toggle collapsed mode:**

```swift
// In MultiContextVocabCardView
@State private var isKeyboardVisible = false

var body: some View {
    // ... content ...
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

### Step 17: Implement Collapsed Mode Layout

**When keyboard is visible, hide list and show minimal UI:**

```swift
var body: some View {
    VStack(spacing: 16) {
        // Header (always visible)
        MultiContextHeaderView(...)

        // Main word (always visible)
        WordDisplayView(...)

        // Tap for example (always visible)
        TapForExampleView(...)

        // Conditional: Full list OR collapsed
        if !isKeyboardVisible {
            UnifiedContextList(...)
        }

        Spacer(minLength: isKeyboardVisible ? 8 : 16)

        // Input + Button (always visible)
        InputFieldView(...)
        ActionButtonView(...)
    }
}
```

---

### Step 18: Handle Row Expansion on Result

**Expand current row when showing result:**

```swift
// In UnifiedContextList
private func isRowExpanded(_ index: Int) -> Bool {
    guard index == currentIndex else { return false }

    switch state {
    case .showingResult:
        return true
    default:
        return false
    }
}
```

**On "Continuar" tap:**
1. Row collapses (animated)
2. List reorders with new current at top
3. New current row gets highlighted background

---

### Step 19: Remove Old Components and Clean Up

**Components to remove/refactor:**
1. Remove `MiniProgressIndicators` - replaced by `HeaderProgressSymbols`
2. Remove `ContextProgressIndicator` - no longer needed
3. Remove `BlurredAnswer` - replaced by `PlaceholderAnswer`
4. Refactor `CurrentContextView` - extract "Tap for example"
5. Remove `ActiveContextCard` wrapper - no longer needed for this design
6. Update `CompletedContextsView` - only used in `.complete` state summary

**Update body structure:**
```swift
var body: some View {
    VStack(spacing: 16) {
        MultiContextHeaderView(
            cefrLevel: cefrLevel,
            contexts: contexts,
            completedContexts: completedContexts,
            currentIndex: currentContextIndex,
            currentContext: currentContext  // For context tag
        )

        WordDisplayView(word: word, direction: direction)

        TapForExampleView(...)

        if isExampleRevealed {
            ExampleSentenceView(...)
        }

        if !isKeyboardVisible {
            UnifiedContextList(...)
        }

        Spacer(minLength: isKeyboardVisible ? 8 : 16)

        InputFieldView(...)
        ActionButtonView(...)
    }
}
```

---

### Step 20: Update Tests

**New/modified tests for unified list:**

```swift
// MARK: - Unified Context List Tests

func testUnifiedListShowsAllContexts() throws {
    // Verify all 3 contexts appear in list
}

func testUnifiedListOrderCurrentFirst() throws {
    // Current context should be first in list
}

func testUnifiedListShowsPlaceholderForUnanswered() throws {
    // Upcoming contexts show dot placeholder
}

func testHeaderShowsProgressSymbols() throws {
    // Header shows ✓ ✗ ○ symbols
}

func testContextTagInHeader() throws {
    // Context tag appears in header right side
}

func testListHiddenWhenKeyboardVisible() throws {
    // List should collapse when keyboard shows
}

func testRowExpandsOnResult() throws {
    // Current row expands in showingResult state
}

func testTapIncorrectRevealsWrongAnswer() throws {
    // Tapping incorrect row shows strikethrough wrong answer
}
```

---

## Out of Scope (YAGNI)

- [ ] Hybrid A+C (collapsing pills when keyboard shown) - Replaced by unified list design
- [ ] Scroll view for 6+ indicators - Now using scrollable unified list
- [ ] Custom spring interpolation - Default animations sufficient
- [ ] Separate animation phase state - View-level `@State` is enough
- [ ] ViaVeredaUI component extraction - Keep in App layer until proven reusable
