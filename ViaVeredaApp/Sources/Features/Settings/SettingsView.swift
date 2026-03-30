import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

struct SettingsView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.theme) var theme
    @State private var viewModel: SettingsViewModel?

    var body: some View {
        NavigationStack {
            List {
                // Language selection
                Section {
                    if let vm = viewModel {
                        Picker(selection: Binding(
                            get: { vm.language },
                            set: { vm.updateLanguage($0) }
                        )) {
                            ForEach(AppLanguage.allCases, id: \.self) { language in
                                Text(language.displayName)
                                    .tag(language)
                            }
                        } label: {
                            Text("settings.language")
                                .foregroundStyle(theme.text)
                        }
                        .pickerStyle(.menu)
                        .accessibilityIdentifier("languagePicker")
                    }
                } header: {
                    Text("settings.language")
                }

                // Vocabulary Level
                Section {
                    if let vm = viewModel {
                        CEFRLevelPickerView(
                            title: "settings.vocab.level.description",
                            selectedLevel: Binding(
                                get: { vm.vocabCEFRLevel },
                                set: { vm.updateVocabCEFRLevel($0) }
                            )
                        )
                    }
                } header: {
                    Text("settings.vocab.level")
                }

                // Preset selection
                Section {
                    if let vm = viewModel {
                        PresetPickerView(
                            presets: vm.presets,
                            selectedPresetId: Binding(
                                get: { vm.selectedPresetId },
                                set: { vm.updateSelectedPreset($0) }
                            ),
                            knowledgeScore: vm.knowledgeScore
                        )
                    }
                } header: {
                    Text("Presets")
                }

                // Session Settings
                Section {
                    if let vm = viewModel {
                        Stepper(value: Binding(
                            get: { vm.cardsPerSession },
                            set: { vm.updateCardsPerSession($0) }
                        ), in: 1...50, step: 1) {
                            HStack {
                                Text("settings.cards.per.session")
                                    .foregroundStyle(theme.text)
                                Spacer()
                                Text("\(vm.cardsPerSession)")
                                    .foregroundStyle(theme.secondary)
                                    .bold()
                            }
                        }
                        .accessibilityIdentifier("cardsPerSessionStepper")
                    }
                } header: {
                    Text("settings.session")
                }

                // Practice Types
                Section {
                    if let vm = viewModel {
                        Toggle(isOn: Binding(
                            get: { vm.conjugationPracticeEnabled },
                            set: { vm.updateConjugationPracticeEnabled($0) }
                        )) {
                            Text("settings.practice.conjugations")
                                .foregroundStyle(theme.text)
                        }
                        .accessibilityIdentifier("conjugationPracticeToggle")

                        Toggle(isOn: Binding(
                            get: { vm.vocabularyPracticeEnabled },
                            set: { vm.updateVocabularyPracticeEnabled($0) }
                        )) {
                            Text("settings.practice.vocabulary")
                                .foregroundStyle(theme.text)
                        }
                        .accessibilityIdentifier("vocabularyPracticeToggle")
                    }
                } header: {
                    Text("settings.practice.types")
                }

                // Reference
                Section {
                    NavigationLink {
                        TenseBrowserView()
                    } label: {
                        Text("Tense Reference")
                            .foregroundStyle(theme.text)
                    }
                    .accessibilityIdentifier("tenseReferenceLink")
                } header: {
                    Text("Reference")
                }
            }
            .navigationTitle("settings.title")
        }
        .id(dependencies.currentLanguage)
        .task {
            if viewModel == nil {
                viewModel = dependencies.makeSettingsViewModel()
            }
            await viewModel?.loadSettings()
        }
    }
}

struct PresetPickerView: View {
    let presets: [Preset]
    @Binding var selectedPresetId: String?
    let knowledgeScore: Double

    private var selectedPreset: Preset? {
        presets.first { $0.id == selectedPresetId }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("Default presets:", selection: Binding(
                get: { selectedPresetId ?? "" },
                set: { selectedPresetId = $0.isEmpty ? nil : $0 }
            )) {
                Text("-----").tag("")
                ForEach(presets) { preset in
                    Text(preset.name).tag(preset.id)
                }
            }
            .pickerStyle(.menu)

            if let preset = selectedPreset {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Preset details:")
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Tenses:")
                            .font(.subheadline)
                        TenseTagsView(tenses: preset.tenses)
                    }

                    HStack {
                        Text("Persons:")
                            .font(.subheadline)
                        Text("eu, ele, nós, eles")
                            .foregroundStyle(.secondary)
                    }

                    KnowledgeScoreView(score: knowledgeScore)
                }
                .padding()
                .glassCard()
            }
        }
    }
}

struct KnowledgeScoreView: View {
    let score: Double

    var body: some View {
        HStack {
            Text("Knowledge score:")

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.gray.opacity(0.3))

                    RoundedRectangle(cornerRadius: 4)
                        .fill(progressColor)
                        .frame(width: geometry.size.width * score)
                }
            }
            .frame(height: 12)

            Text(percentageText)
                .font(.subheadline)
                .monospacedDigit()
        }
    }

    private var percentageText: String {
        String(format: "%.1f%%", score * 100)
    }

    private var progressColor: Color {
        switch score {
        case 0..<0.33: return .red
        case 0.33..<0.66: return .yellow
        default: return .green
        }
    }
}

struct TenseTagsView: View {
    let tenses: [Tense]

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(displayTenses, id: \.self) { tense in
                Text(tense.displayName)
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(tagColor(for: tense).opacity(0.15))
                    .foregroundStyle(tagColor(for: tense))
                    .clipShape(Capsule())
                    .accessibilityLabel(tense.displayName)
            }
        }
        .animation(.default, value: displayTenses)
    }

    private var displayTenses: [Tense] {
        var seen = Set<Tense>()
        var ordered: [Tense] = []

        for tense in tenses {
            if seen.insert(tense).inserted {
                ordered.append(tense)
            }
        }

        return ordered.sorted { $0.displayName < $1.displayName }
    }

    private func tagColor(for tense: Tense) -> Color {
        switch tense {
        case .presente, .preteritoPerfeito, .preteritoImperfeito, .futuroDoPresente,
             .futuroDoPreterito, .gerundioParticipio:
            return Color.green
        case .presenteContinuo, .passadoContinuo, .futuroContinuo:
            return Color.mint
        case .presenteDoSubjuntivo, .preteritoImperfeitoDoSubjuntivo, .futuroDoSubjuntivo,
             .presenteContinuoDoSubjuntivo, .passadoContinuoDoSubjuntivo, .futuroContinuoDoSubjuntivo,
             .preteritoPerfeitoDoSubjuntivo, .preteritoMaisQuePerfeitoDoSubjuntivo, .futuroCompostoDoSubjuntivo:
            return Color.purple
        case .imperativo, .imperativoAfirmativo, .imperativoNegativo:
            return Color.orange
        case .futuroComposto, .preteritoPerfeitoComposto, .maisQuePerfeitoComposto,
             .futuroDoPresenteComposto, .futuroDoPreterítoComposto:
            return Color.blue
        case .infinitivoPessoal, .infinitivoPessoalComposto:
            return Color.teal
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        layout(proposal: proposal, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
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

#Preview {
    SettingsView()
        .environment(try! AppDependencies())
}
