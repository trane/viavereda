import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

struct StatsView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.theme) var theme
    @State private var viewModel: StatsViewModel?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Streak Section
                    streakCard

                    // Per-Type Mastery Section
                    masteryBreakdownSection

                    // Calendar Heat Map Section
                    calendarHeatMapSection

                    // Daily Cards Completed Section
                    dailyCardsSection

                    // Tense Mastery Section
                    tenseMasterySection

                    // Weak Verbs Section
                    weakVerbsSection
                }
                .padding()
            }
            .navigationTitle("Statistics")
            .task {
                if viewModel == nil {
                    viewModel = dependencies.makeStatsViewModel()
                }
                await viewModel?.loadStats()
            }
        }
    }

    private var streakCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "flame.fill")
                    .font(.headline)
                    .foregroundStyle(theme.accent)
                Text("Current Streak")
                    .font(.headline)
            }

            Text("\(viewModel?.currentStreak ?? 0) days")
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(theme.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(theme.accent.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var masteryBreakdownSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Mastery")
                .font(.headline)

            if let vm = viewModel {
                MasteryBreakdownView(
                    conjugationMastery: vm.conjugationMastery,
                    vocabMastery: vm.vocabMastery
                )
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(theme.success.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var tenseMasterySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Tense Mastery")
                .font(.headline)

            if let vm = viewModel {
                ForEach(Tense.allCases, id: \.self) { tense in
                    TenseMasteryRow(
                        tense: tense,
                        percentage: vm.tenseMastery[tense] ?? 0.0
                    )
                }
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(theme.primary.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var weakVerbsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Verbs to Practice")
                .font(.headline)

            if let vm = viewModel {
                if vm.weakVerbs.isEmpty {
                    Text("No data yet. Start practicing!")
                        .foregroundStyle(theme.secondaryText)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(vm.weakVerbs, id: \.verbId) { weakVerb in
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
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(theme.error.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var calendarHeatMapSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Practice Calendar")
                .font(.headline)

            if let vm = viewModel {
                if vm.calendarData.isEmpty {
                    Text("No practice data yet.")
                        .foregroundStyle(theme.secondaryText)
                } else {
                    CalendarHeatMapView(calendarData: vm.calendarData, theme: theme)
                }
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(theme.primary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var dailyCardsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Cards Completed")
                .font(.headline)

            if let vm = viewModel {
                HStack(spacing: 24) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Total (90 days)")
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)
                        Text("\(vm.totalCardsCompleted)")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.primary)
                    }

                    Divider()
                        .frame(height: 40)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Daily Average")
                            .font(.caption)
                            .foregroundStyle(theme.secondaryText)
                        Text(String(format: "%.1f", vm.averageCardsPerDay))
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.primary)
                    }
                }
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(theme.secondary.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

struct CalendarHeatMapView: View {
    let calendarData: [CalendarDay]
    let theme: Theme

    // Calculate grid columns (13 columns for ~13 weeks in 90 days)
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 13)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(calendarData) { day in
                Rectangle()
                    .fill(colorForIntensity(day.intensity))
                    .frame(height: 12)
                    .clipShape(RoundedRectangle(cornerRadius: 2))
                    .accessibilityLabel(accessibilityLabel(for: day))
            }
        }
    }

    private func colorForIntensity(_ intensity: Double) -> Color {
        if intensity == 0 {
            return theme.primary.opacity(0.1)
        } else if intensity < 0.25 {
            return theme.accent.opacity(0.3)
        } else if intensity < 0.5 {
            return theme.accent.opacity(0.5)
        } else if intensity < 0.75 {
            return theme.accent.opacity(0.7)
        } else {
            return theme.accent
        }
    }

    private func accessibilityLabel(for day: CalendarDay) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        return "\(formatter.string(from: day.date)): \(day.count) cards"
    }
}

struct TenseMasteryRow: View {
    @Environment(\.theme) var theme
    let tense: Tense
    let percentage: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(tenseName)
                    .font(.subheadline)
                Spacer()
                Text("\(Int(percentage))%")
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)
            }

            ProgressView(value: percentage / 100.0)
                .tint(theme.primary)
        }
    }

    private var tenseName: String {
        tense.displayName
    }
}

struct MasteryBreakdownView: View {
    @Environment(\.theme) var theme
    let conjugationMastery: Double
    let vocabMastery: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Conjugations row
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Conjugations")
                        .font(.subheadline)
                    Spacer()
                    Text("\(Int(conjugationMastery))%")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                }

                ProgressView(value: conjugationMastery / 100.0)
                    .tint(theme.primary)
            }

            // Vocabulary row
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Vocabulary")
                        .font(.subheadline)
                    Spacer()
                    Text("\(Int(vocabMastery))%")
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                }

                ProgressView(value: vocabMastery / 100.0)
                    .tint(theme.secondary)
            }
        }
    }
}

#Preview {
    StatsView()
        .environment(try! AppDependencies())
}
