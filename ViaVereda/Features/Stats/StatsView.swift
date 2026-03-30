import SwiftUI
import ViaVeredaCore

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
                        ForEach(vm.weakVerbs, id: \.self) { verbId in
                            HStack(spacing: 12) {
                                Image(systemName: "flag.fill")
                                    .foregroundStyle(theme.error)
                                    .font(.caption)
                                Text(verbId)
                                    .font(.subheadline)
                                Spacer()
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
        switch tense {
        case .presente:
            return "Presente"
        case .preteritoPerfeito:
            return "Pretérito Perfeito"
        case .preteritoImperfeito:
            return "Pretérito Imperfeito"
        case .futuroDoPresente:
            return "Futuro do Presente"
        case .futuroDoPreterito:
            return "Futuro do Pretérito"
        case .presenteDoSubjuntivo:
            return "Presente do Subjuntivo"
        case .preteritoImperfeitoDoSubjuntivo:
            return "Pretérito Imperfeito do Subjuntivo"
        case .futuroDoSubjuntivo:
            return "Futuro do Subjuntivo"
        case .imperativo:
            return "Imperativo"
        case .gerundioParticipio:
            return "Gerúndio e Particípio"
        case .futuroComposto:
            return "Futuro Composto"
        case .preteritoPerfeitoComposto:
            return "Pretérito Perfeito Composto"
        case .maisQuePerfeitoComposto:
            return "Mais Que Perfeito Composto"
        }
    }
}

#Preview {
    StatsView()
        .environment(try! AppDependencies())
}
