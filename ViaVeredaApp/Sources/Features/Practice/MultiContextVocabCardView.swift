import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

// MARK: - State Machine

/// State machine for multi-context vocabulary card practice.
///
/// The card progresses through multiple contexts for the same word,
/// requiring the user to answer correctly for all contexts to pass.
enum MultiContextState: Equatable {
    /// User is typing an answer for the context at the given index
    case typing(contextIndex: Int)
    /// Showing result for the context at the given index
    case showingResult(contextIndex: Int, isCorrect: Bool)
    /// All contexts have been answered
    case complete(allCorrect: Bool)
}

// MARK: - Context Meaning

/// A single context-meaning pair for multi-context practice.
///
/// Represents one meaning of a word with its context and example sentence.
struct ContextMeaning: Identifiable, Equatable {
    let id: String
    let context: String
    let translation: String
    let example: String
    let cefrLevel: CEFRLevel

    /// The translation stripped of any parenthetical context.
    /// Use this for display; the full `translation` field is used for validation.
    ///
    /// Examples:
    /// - "reins (for controlling a horse)" -> "reins"
    /// - "starter (sports player)" -> "starter"
    var displayTranslation: String {
        if let parenIndex = translation.firstIndex(of: "(") {
            let beforeParen = translation[..<parenIndex]
            return String(beforeParen).trimmingCharacters(in: .whitespaces)
        }
        return translation
    }

    init(context: String, translation: String, example: String, cefrLevel: CEFRLevel) {
        self.id = "\(context)-\(translation)"
        self.context = context
        self.translation = translation
        self.example = example
        self.cefrLevel = cefrLevel
    }
}

// MARK: - Completed Context Result

/// Tracks a completed context with the user's answer.
struct CompletedContext: Identifiable, Equatable {
    let id: String
    let context: String
    let userAnswer: String
    let correctAnswer: String
    let isCorrect: Bool
    let cefrLevel: CEFRLevel

    /// The correct answer stripped of any parenthetical context for display.
    var displayCorrectAnswer: String {
        if let parenIndex = correctAnswer.firstIndex(of: "(") {
            let beforeParen = correctAnswer[..<parenIndex]
            return String(beforeParen).trimmingCharacters(in: .whitespaces)
        }
        return correctAnswer
    }
}

// MARK: - MultiContextVocabCardView

/// A card view for multi-context vocabulary practice.
///
/// Progressively tests the user on all contexts/meanings of a word.
/// - PT -> EN: Shows Portuguese word, user types English translation for each context
/// - EN -> PT: Shows English word + context, user types Portuguese translation
///
/// The card passes only if ALL contexts are answered correctly.
struct MultiContextVocabCardView: View {
    @Environment(\.theme) var theme

    let word: String
    let direction: VocabReviewDirection
    let cefrLevel: CEFRLevel
    let contexts: [ContextMeaning]
    let state: MultiContextState
    let completedContexts: [CompletedContext]
    let userAnswer: String
    let onSubmitAnswer: (String) -> Void
    let onContinue: () -> Void
    let onRevealExample: (Int) -> Void

    @State private var inputText: String = ""
    @State private var revealedExampleIndex: Int?
    @FocusState private var isInputFocused: Bool
    @State private var isKeyboardVisible = false

    /// The current context being tested (nil if complete)
    private var currentContext: ContextMeaning? {
        switch state {
        case .typing(let index), .showingResult(let index, _):
            return contexts.indices.contains(index) ? contexts[index] : nil
        case .complete:
            return nil
        }
    }

    /// The current context index
    private var currentContextIndex: Int? {
        switch state {
        case .typing(let index), .showingResult(let index, _):
            return index
        case .complete:
            return nil
        }
    }

    /// The CEFR level for the current context being tested
    /// Uses the current context's specific CEFR level, or falls back to card-level CEFR
    private var currentCefrLevel: CEFRLevel {
        currentContext?.cefrLevel ?? cefrLevel
    }

    var body: some View {
        VStack(spacing: 16) {
            // Header with symbols and context tag
            MultiContextHeaderView(
                cefrLevel: currentCefrLevel,
                contexts: contexts,
                completedContexts: completedContexts,
                currentIndex: currentContextIndex
            )

            // Main word display
            WordDisplayView(
                word: word,
                direction: direction,
                currentContext: currentContext
            )

            // Tap for example (always visible when there's a current context)
            if let currentContext = currentContext {
                if direction == .ptToEn && !currentContext.example.isEmpty {
                    if revealedExampleIndex == currentContextIndex {
                        ExampleSentenceView(example: currentContext.example)
                    } else {
                        TouchToRevealHint()
                            .onTapGesture {
                                revealedExampleIndex = currentContextIndex
                            }
                    }
                }
            }

            // Unified context list (hidden when keyboard visible)
            if !isKeyboardVisible {
                switch state {
                case .typing, .showingResult:
                    UnifiedContextList(
                        contexts: contexts,
                        completedContexts: completedContexts,
                        currentIndex: currentContextIndex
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
                MultiContextInputView(
                    inputText: $inputText,
                    isInputFocused: $isInputFocused,
                    onSubmit: submitAnswer
                )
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
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: 24,
                topTrailingRadius: 24
            )
            .fill(.ultraThinMaterial)
        )
        .animation(.spring(duration: 0.2), value: state)
        .onAppear {
            if case .typing = state {
                isInputFocused = true
            }
        }
        .onChange(of: state) { _, newState in
            switch newState {
            case .typing:
                inputText = ""
                isInputFocused = true
            case .showingResult(_, let isCorrect):
                isInputFocused = false
                triggerHaptic(isCorrect: isCorrect)
            case .complete(let allCorrect):
                isInputFocused = false
                triggerHaptic(isCorrect: allCorrect)
            }
        }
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

    private func submitAnswer() {
        guard !inputText.isEmpty else { return }
        onSubmitAnswer(inputText)
    }

    private func triggerHaptic(isCorrect: Bool) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(isCorrect ? .success : .error)
    }

    private func handleContinue() {
        isInputFocused = false  // Dismiss keyboard

        // Small delay to let keyboard dismiss before animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            onContinue()
        }
    }
}

// MARK: - MultiContextHeaderView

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
        VStack(spacing: 8) {
            // Top row: CEFR badge + context tag
            HStack {
                // Left: CEFR badge
                Text(cefrLevel.rawValue.uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .glassTag()

                Spacer()

                // Right: Current context tag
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
}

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

// MARK: - CEFRBadge

/// Small CEFR level badge.
struct CEFRBadge: View {
    @Environment(\.theme) var theme

    let level: CEFRLevel

    var body: some View {
        Text(level.rawValue.uppercased())
            .font(.caption2.weight(.semibold))
            .foregroundStyle(theme.primary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(theme.primary.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

// MARK: - UnifiedContextRow

/// A single row in the unified context list.
/// Tapping an incorrect row toggles between showing the wrong answer and the correct answer.
struct UnifiedContextRow: View {
    @Environment(\.theme) var theme
    @State private var showingWrongAnswer = false

    let context: ContextMeaning
    let index: Int
    let completedContext: CompletedContext?
    let isCurrent: Bool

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
                .foregroundStyle(theme.text)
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
                        .foregroundStyle(completed.isCorrect ? theme.success : theme.text)
                }
            } else {
                PlaceholderAnswer()
            }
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
        .animation(.easeInOut(duration: 0.2), value: showingWrongAnswer)
        .accessibilityIdentifier("unifiedContextRow-\(index)")
    }

    @ViewBuilder
    private var rowBackground: some View {
        if isCurrent {
            // Current row: highlighted
            theme.primary.opacity(0.1)
        } else if let completed = completedContext, completed.isCorrect {
            // Correct result: green tint
            theme.success.opacity(0.1)
        } else {
            // Default
            theme.secondaryBackground.opacity(0.5)
        }
    }
}

// MARK: - UnifiedContextList

/// Shows all contexts in a unified scrollable list.
struct UnifiedContextList: View {
    @Environment(\.theme) var theme

    let contexts: [ContextMeaning]
    let completedContexts: [CompletedContext]
    let currentIndex: Int?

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
                            isCurrent: index == currentIndex
                        )
                    }
                }
            }
        }
        .accessibilityIdentifier("unifiedContextList")
    }
}

// MARK: - WordDisplayView

struct WordDisplayView: View {
    @Environment(\.theme) var theme

    let word: String
    let direction: VocabReviewDirection
    let currentContext: ContextMeaning?

    private var displayText: String {
        switch direction {
        case .ptToEn:
            return word
        case .enToPt:
            // Show English translation stripped of parenthetical context
            if let context = currentContext {
                return context.displayTranslation
            }
            return word
        }
    }

    private var accessibilityId: String {
        switch direction {
        case .ptToEn:
            return "multiContextPortugueseWord"
        case .enToPt:
            return "multiContextEnglishWord"
        }
    }

    var body: some View {
        Text(displayText)
            .font(.largeTitle.weight(.bold))
            .foregroundStyle(theme.text)
            .multilineTextAlignment(.center)
            .accessibilityIdentifier(accessibilityId)
    }
}

// MARK: - CurrentContextView

struct CurrentContextView: View {
    @Environment(\.theme) var theme

    let context: ContextMeaning
    let direction: VocabReviewDirection
    let isExampleRevealed: Bool
    let onTapToReveal: () -> Void

    /// Whether to show example sentences.
    /// For EN→PT, examples are in Portuguese and would reveal the answer.
    private var shouldShowExample: Bool {
        direction == .ptToEn && !context.example.isEmpty
    }

    var body: some View {
        VStack(spacing: 12) {
            // Context tag (shown for both directions)
            Text(context.context)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(theme.primary)
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .glassTag()
                .accessibilityIdentifier("multiContextTag")
                .onTapGesture {
                    if shouldShowExample {
                        onTapToReveal()
                    }
                }

            // Blurred answer preview (shows what the user needs to type)
            BlurredAnswer(
                answer: context.displayTranslation,
                isRevealed: false  // Always hidden in typing state
            )

            // Touch-to-reveal example (only for PT→EN direction)
            if shouldShowExample {
                if isExampleRevealed {
                    ExampleSentenceView(example: context.example)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                } else {
                    TouchToRevealHint()
                        .onTapGesture {
                            onTapToReveal()
                        }
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isExampleRevealed)
    }
}

// MARK: - TouchToRevealHint

struct TouchToRevealHint: View {
    @Environment(\.theme) var theme

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "hand.tap")
                .font(.caption2)
            Text("Tap for example")
                .font(.caption2)
        }
        .foregroundStyle(theme.secondaryText.opacity(0.7))
        .accessibilityIdentifier("touchToRevealHint")
    }
}

// MARK: - ExampleSentenceView

struct ExampleSentenceView: View {
    @Environment(\.theme) var theme

    let example: String

    var body: some View {
        Text(example)
            .font(.callout.italic())
            .foregroundStyle(theme.secondaryText)
            .multilineTextAlignment(.center)
            .lineLimit(nil)
            .minimumScaleFactor(0.7)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(theme.secondaryBackground.opacity(0.3))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .accessibilityIdentifier("multiContextExample")
    }
}

// MARK: - ResultView

struct ResultView: View {
    @Environment(\.theme) var theme

    let context: ContextMeaning
    let direction: VocabReviewDirection
    let userAnswer: String
    let correctAnswer: String
    let isCorrect: Bool
    let isExampleRevealed: Bool
    let onTapToReveal: () -> Void

    /// Whether to show example sentences.
    /// For EN→PT, examples are in Portuguese and would reveal the answer.
    private var shouldShowExample: Bool {
        direction == .ptToEn && !context.example.isEmpty
    }

    var body: some View {
        VStack(spacing: 12) {
            // Context tag
            Text(context.context)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(theme.primary)
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .glassTag()
                .accessibilityIdentifier("multiContextResultTag")

            // Answer feedback
            if isCorrect {
                BlurredAnswer(
                    answer: userAnswer,
                    isRevealed: true
                )
                .accessibilityIdentifier("multiContextAnswerCorrect")
            } else {
                VStack(spacing: 8) {
                    Text(userAnswer)
                        .font(.title2)
                        .foregroundStyle(theme.error)
                        .strikethrough()
                        .accessibilityIdentifier("multiContextAnswerIncorrect")

                    BlurredAnswer(
                        answer: correctAnswer,
                        isRevealed: true
                    )
                    .accessibilityIdentifier("multiContextCorrectAnswer")
                }
            }

            // Example sentence (only for PT→EN direction)
            if shouldShowExample {
                if isExampleRevealed {
                    ExampleSentenceView(example: context.example)
                } else {
                    TouchToRevealHint()
                        .onTapGesture {
                            onTapToReveal()
                        }
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isExampleRevealed)
    }
}

// MARK: - CompletedContextsView

struct CompletedContextsView: View {
    @Environment(\.theme) var theme

    let completedContexts: [CompletedContext]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("vocab.completed", tableName: "Localizable")
                .font(.caption.weight(.medium))
                .foregroundStyle(theme.secondaryText)

            ForEach(completedContexts) { completed in
                HStack {
                    Image(systemName: completed.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(completed.isCorrect ? theme.success : theme.error)

                    Text(completed.cefrLevel.rawValue.uppercased())
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(theme.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .glassTag()

                    Text(completed.context)
                        .font(.subheadline)
                        .foregroundStyle(theme.text)

                    Spacer()

                    // Always show the correct answer so users can learn (stripped of parenthetical context)
                    Text(completed.displayCorrectAnswer)
                        .font(.subheadline)
                        .foregroundStyle(completed.isCorrect ? theme.success : theme.text)
                        .accessibilityIdentifier("completedCorrectAnswer")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(theme.secondaryBackground.opacity(0.3))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .accessibilityIdentifier("completedContextsArea")
    }
}

// MARK: - CompletionSummaryView

struct CompletionSummaryView: View {
    @Environment(\.theme) var theme

    let completedContexts: [CompletedContext]
    let allCorrect: Bool

    private var correctCount: Int {
        completedContexts.filter(\.isCorrect).count
    }

    var body: some View {
        VStack(spacing: 16) {
            // Summary icon (only shown when all correct)
            if allCorrect {
                Image(systemName: "star.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(theme.success)
                    .accessibilityIdentifier("completionSuccessIcon")

                // Summary text (only shown when all correct)
                Text("vocab.completion.perfect", tableName: "Localizable")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(theme.text)
                    .accessibilityIdentifier("completionSummaryText")
            }

            Text("vocab.completion.score \(correctCount) \(completedContexts.count)", tableName: "Localizable")
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)
                .accessibilityIdentifier("completionScoreText")

            // All completed contexts
            CompletedContextsView(completedContexts: completedContexts)
        }
    }
}

// MARK: - MultiContextInputView

struct MultiContextInputView: View {
    @Environment(\.theme) var theme

    @Binding var inputText: String
    var isInputFocused: FocusState<Bool>.Binding
    let onSubmit: () -> Void

    var body: some View {
        TextField("vocab.answer.placeholder", text: $inputText)
            .textFieldStyle(.roundedBorder)
            .font(.title3)
            .multilineTextAlignment(.center)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .focused(isInputFocused)
            .onSubmit {
                if !inputText.isEmpty {
                    onSubmit()
                }
            }
            .accessibilityIdentifier("multiContextAnswerTextField")
    }
}

// MARK: - MultiContextActionButton

struct MultiContextActionButton: View {
    @Environment(\.theme) var theme

    let state: MultiContextState
    let isInputEmpty: Bool
    let onAction: () -> Void

    private var buttonText: LocalizedStringKey {
        switch state {
        case .typing:
            return "answer.submit"
        case .showingResult:
            return "result.continue"
        case .complete:
            return "result.finish"
        }
    }

    private var isDisabled: Bool {
        if case .typing = state {
            return isInputEmpty
        }
        return false
    }

    private var accessibilityId: String {
        switch state {
        case .typing:
            return "multiContextSubmitButton"
        case .showingResult:
            return "multiContextContinueButton"
        case .complete:
            return "multiContextFinishButton"
        }
    }

    var body: some View {
        Button {
            onAction()
        } label: {
            Text(buttonText)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(isDisabled ? Color.gray : theme.primary)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .disabled(isDisabled)
        .accessibilityIdentifier(accessibilityId)
    }
}

// MARK: - BlurredAnswer

/// Answer text that's blurred until revealed.
/// Used to show a preview of the answer without giving it away.
struct BlurredAnswer: View {
    @Environment(\.theme) var theme

    let answer: String
    let isRevealed: Bool

    var body: some View {
        Text(answer)
            .font(.title2.weight(.medium))  // Larger for better visibility
            .foregroundStyle(isRevealed ? theme.success : theme.secondaryText)
            .blur(radius: isRevealed ? 0 : 6)  // Slightly less blur for hint
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(theme.secondaryBackground.opacity(isRevealed ? 0 : 0.3))
            )
            .animation(.easeInOut(duration: 0.2), value: isRevealed)
            .accessibilityHidden(!isRevealed)  // Hide blurred text from VoiceOver
            .accessibilityIdentifier(isRevealed ? "revealedAnswer" : "blurredAnswer")
    }
}

// MARK: - Previews

#Preview("PT->EN Typing - First Context") {
    VStack {
        Spacer()

        MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: [
                ContextMeaning(context: "basketball", translation: "court", example: "Os atletas entraram na quadra", cefrLevel: .a2),
                ContextMeaning(context: "geography", translation: "block", example: "O restaurante fica a duas quadras", cefrLevel: .b1),
                ContextMeaning(context: "time", translation: "season", example: "A quadra natalicia e especial", cefrLevel: .b2)
            ],
            state: .typing(contextIndex: 0),
            completedContexts: [],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )
    }
    .background {
        BackgroundView()
    }
    .ignoresSafeArea()
}

#Preview("PT->EN Result - Correct") {
    VStack {
        Spacer()

        MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: [
                ContextMeaning(context: "basketball", translation: "court", example: "Os atletas entraram na quadra", cefrLevel: .a2),
                ContextMeaning(context: "geography", translation: "block", example: "O restaurante fica a duas quadras", cefrLevel: .b1)
            ],
            state: .showingResult(contextIndex: 0, isCorrect: true),
            completedContexts: [],
            userAnswer: "court",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )
    }
    .background {
        BackgroundView()
    }
    .ignoresSafeArea()
}

#Preview("PT->EN Result - Incorrect") {
    VStack {
        Spacer()

        MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: [
                ContextMeaning(context: "basketball", translation: "court", example: "Os atletas entraram na quadra", cefrLevel: .a2),
                ContextMeaning(context: "geography", translation: "block", example: "O restaurante fica a duas quadras", cefrLevel: .b1)
            ],
            state: .showingResult(contextIndex: 0, isCorrect: false),
            completedContexts: [],
            userAnswer: "field",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )
    }
    .background {
        BackgroundView()
    }
    .ignoresSafeArea()
}

#Preview("PT->EN Typing - Second Context") {
    VStack {
        Spacer()

        MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: [
                ContextMeaning(context: "basketball", translation: "court", example: "Os atletas entraram na quadra", cefrLevel: .a2),
                ContextMeaning(context: "geography", translation: "block", example: "O restaurante fica a duas quadras", cefrLevel: .b1)
            ],
            state: .typing(contextIndex: 1),
            completedContexts: [
                CompletedContext(id: "0", context: "basketball", userAnswer: "court", correctAnswer: "court", isCorrect: true, cefrLevel: .a2)
            ],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )
    }
    .background {
        BackgroundView()
    }
    .ignoresSafeArea()
}

#Preview("Complete - All Correct") {
    VStack {
        Spacer()

        MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: [
                ContextMeaning(context: "basketball", translation: "court", example: "Os atletas entraram na quadra", cefrLevel: .a2),
                ContextMeaning(context: "geography", translation: "block", example: "O restaurante fica a duas quadras", cefrLevel: .b1)
            ],
            state: .complete(allCorrect: true),
            completedContexts: [
                CompletedContext(id: "0", context: "basketball", userAnswer: "court", correctAnswer: "court", isCorrect: true, cefrLevel: .a2),
                CompletedContext(id: "1", context: "geography", userAnswer: "block", correctAnswer: "block", isCorrect: true, cefrLevel: .b1)
            ],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )
    }
    .background {
        BackgroundView()
    }
    .ignoresSafeArea()
}

#Preview("Complete - Some Incorrect") {
    VStack {
        Spacer()

        MultiContextVocabCardView(
            word: "a quadra",
            direction: .ptToEn,
            cefrLevel: .a2,
            contexts: [
                ContextMeaning(context: "basketball", translation: "court", example: "Os atletas entraram na quadra", cefrLevel: .a2),
                ContextMeaning(context: "geography", translation: "block", example: "O restaurante fica a duas quadras", cefrLevel: .b1)
            ],
            state: .complete(allCorrect: false),
            completedContexts: [
                CompletedContext(id: "0", context: "basketball", userAnswer: "court", correctAnswer: "court", isCorrect: true, cefrLevel: .a2),
                CompletedContext(id: "1", context: "geography", userAnswer: "street", correctAnswer: "block", isCorrect: false, cefrLevel: .b1)
            ],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )
    }
    .background {
        BackgroundView()
    }
    .ignoresSafeArea()
}

#Preview("EN->PT Typing") {
    VStack {
        Spacer()

        MultiContextVocabCardView(
            word: "a quadra",
            direction: .enToPt,
            cefrLevel: .a2,
            contexts: [
                ContextMeaning(context: "basketball", translation: "court", example: "Os atletas entraram na quadra", cefrLevel: .a2),
                ContextMeaning(context: "geography", translation: "block", example: "O restaurante fica a duas quadras", cefrLevel: .b1)
            ],
            state: .typing(contextIndex: 0),
            completedContexts: [],
            userAnswer: "",
            onSubmitAnswer: { _ in },
            onContinue: {},
            onRevealExample: { _ in }
        )
    }
    .background {
        BackgroundView()
    }
    .ignoresSafeArea()
}
