import SwiftUI
import ViaVeredaCore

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

// Simple FlowLayout for horizontal wrapping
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
    TenseTagsView(tenses: Tense.allCases)
        .padding()
        .previewLayout(.sizeThatFits)
}
