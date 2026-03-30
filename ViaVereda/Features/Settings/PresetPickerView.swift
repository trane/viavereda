import SwiftUI
import ViaVeredaCore

struct PresetPickerView: View {
    let presets: [Preset]
    @Binding var selectedPresetId: String?
    let knowledgeScore: Double

    var selectedPreset: Preset? {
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
                .background(Color(.systemGray6))
                .cornerRadius(12)
            }
        }
    }
}

#Preview {
    PresetPickerView(
        presets: [
            Preset(id: "a1-1", name: "A1 - level 1", tenses: [.presente], verbs: ["ser"], persons: nil),
            Preset(id: "a1-2", name: "A1 - level 2", tenses: [.presente, .preteritoPerfeito], verbs: nil, persons: nil)
        ],
        selectedPresetId: .constant("a1-1"),
        knowledgeScore: 0.324
    )
    .padding()
}
