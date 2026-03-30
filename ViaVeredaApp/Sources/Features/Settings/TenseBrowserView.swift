import SwiftUI
import ViaVeredaCore
import ViaVeredaUI

struct TenseBrowserView: View {
    @Environment(\.theme) var theme

    var body: some View {
        List {
            ForEach(Tense.allCases, id: \.self) { tense in
                NavigationLink {
                    TenseExplanationView(tense: tense)
                } label: {
                    Text(tense.displayName)
                        .foregroundStyle(theme.text)
                }
                .accessibilityIdentifier("tenseRow-\(tense.rawValue)")
            }
        }
        .navigationTitle("Tense Reference")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        TenseBrowserView()
    }
}
