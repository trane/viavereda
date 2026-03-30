import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

struct TenseExplanationModal: View {
    @Environment(\.theme) var theme
    @Environment(\.dismiss) var dismiss
    @Environment(AppDependencies.self) private var dependencies
    let tense: Tense

    @State private var patterns: TensePatterns?

    private var explanation: TenseExplanation {
        TenseExplanation.forTense(tense)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Tense Name and Hint
                    VStack(alignment: .leading, spacing: 8) {
                        Text(tense.displayName)
                            .font(.title.weight(.bold))
                            .foregroundStyle(theme.text)
                            .accessibilityIdentifier("tenseDisplayName")

                        Text(LocalizedStringKey(tense.hintKey))
                            .font(.body)
                            .foregroundStyle(theme.secondaryText)
                            .accessibilityIdentifier("tenseHint")
                    }

                    // Your Patterns Section
                    if let patterns = patterns, patterns.hasSufficientData {
                        yourPatternsSection(patterns: patterns)
                    }

                    // Common Mistakes Section
                    if !explanation.commonMistakeKeys.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("tense.explanation.common.mistakes.title")
                                .font(.headline)
                                .foregroundStyle(theme.text)
                                .accessibilityIdentifier("commonMistakesTitle")

                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(Array(explanation.commonMistakeKeys.enumerated()), id: \.offset) { index, mistakeKey in
                                    HStack(alignment: .top, spacing: 8) {
                                        Text("•")
                                            .foregroundStyle(theme.secondaryText)
                                        Text(LocalizedStringKey(mistakeKey))
                                            .font(.body)
                                            .foregroundStyle(theme.text)
                                            .accessibilityIdentifier("commonMistake-\(index)")
                                    }
                                }
                            }
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    // Example Sentences Section
                    if !explanation.exampleSentences.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("tense.explanation.examples.title")
                                .font(.headline)
                                .foregroundStyle(theme.text)
                                .accessibilityIdentifier("examplesTitle")

                            VStack(alignment: .leading, spacing: 12) {
                                ForEach(Array(explanation.exampleSentences.enumerated()), id: \.offset) { index, sentence in
                                    Text(sentence)
                                        .font(.body)
                                        .foregroundStyle(theme.text)
                                        .italic()
                                        .accessibilityIdentifier("exampleSentence-\(index)")
                                }
                            }
                        }
                        .padding()
                        .background(theme.primary.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding()
            }
            .navigationTitle("tense.explanation.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text("tense.explanation.close")
                            .foregroundStyle(theme.primary)
                    }
                    .accessibilityIdentifier("closeButton")
                }
            }
            .task {
                await loadPatterns()
            }
        }
    }

    // MARK: - Your Patterns Section

    @ViewBuilder
    private func yourPatternsSection(patterns: TensePatterns) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Your Patterns")
                .font(.headline)
                .foregroundStyle(theme.text)
                .accessibilityIdentifier("yourPatternsTitle")

            // Person-level patterns
            if !patterns.personStats.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Error rate by person:")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityIdentifier("personPatternsLabel")

                    ForEach(patterns.personStats) { pattern in
                        patternRow(
                            label: pattern.displayName,
                            errorRate: pattern.errorRate,
                            attempts: pattern.totalAttempts,
                            id: "personPattern-\(pattern.id)"
                        )
                    }
                }
            }

            // Ending-level patterns
            if !patterns.endingStats.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Error rate by verb ending:")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityIdentifier("endingPatternsLabel")

                    ForEach(patterns.endingStats) { pattern in
                        patternRow(
                            label: pattern.displayName,
                            errorRate: pattern.errorRate,
                            attempts: pattern.totalAttempts,
                            id: "endingPattern-\(pattern.id)"
                        )
                    }
                }
            }
        }
        .padding()
        .background(theme.primary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private func patternRow(label: String, errorRate: Double, attempts: Int, id: String) -> some View {
        HStack {
            Text(label)
                .font(.body)
                .foregroundStyle(theme.text)
                .frame(width: 80, alignment: .leading)

            ProgressView(value: errorRate)
                .tint(errorRateColor(errorRate))
                .frame(maxWidth: .infinity)

            Text("\(Int(errorRate * 100))%")
                .font(.caption)
                .foregroundStyle(theme.secondaryText)
                .frame(width: 40, alignment: .trailing)

            Text("(\(attempts))")
                .font(.caption2)
                .foregroundStyle(theme.secondaryText)
        }
        .accessibilityIdentifier(id)
    }

    private func errorRateColor(_ rate: Double) -> Color {
        if rate >= 0.5 {
            return .red
        } else if rate >= 0.3 {
            return .orange
        } else {
            return .green
        }
    }

    // MARK: - Data Loading

    private func loadPatterns() async {
        let analytics = await dependencies.analyticsService.getAnalytics()
        patterns = TensePatterns(tense: tense, analytics: analytics)
    }
}

#Preview {
    TenseExplanationModal(tense: .presente)
}

#Preview("Pretérito Perfeito") {
    TenseExplanationModal(tense: .preteritoPerfeito)
}

#Preview("Subjuntivo") {
    TenseExplanationModal(tense: .presenteDoSubjuntivo)
}
