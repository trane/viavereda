import SwiftUI

struct KnowledgeScoreView: View {
    let score: Double // 0.0 to 1.0

    var body: some View {
        HStack {
            Text("Knowledge score:")

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // Background
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.gray.opacity(0.3))

                    // Progress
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

#Preview {
    VStack(spacing: 20) {
        KnowledgeScoreView(score: 0.0)
        KnowledgeScoreView(score: 0.25)
        KnowledgeScoreView(score: 0.5)
        KnowledgeScoreView(score: 0.75)
        KnowledgeScoreView(score: 1.0)
    }
    .padding()
}
