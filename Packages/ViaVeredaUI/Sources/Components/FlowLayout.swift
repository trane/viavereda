import SwiftUI

/// A layout that arranges views horizontally, wrapping to new lines when needed.
///
/// Usage:
/// ```swift
/// FlowLayout(spacing: 8) {
///     ForEach(items, id: \.self) { item in
///         Text(item)
///             .glassTag()
///     }
/// }
/// ```
public struct FlowLayout: Layout {
    public var spacing: CGFloat

    public init(spacing: CGFloat = 8) {
        self.spacing = spacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        layout(proposal: proposal, subviews: subviews).size
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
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
