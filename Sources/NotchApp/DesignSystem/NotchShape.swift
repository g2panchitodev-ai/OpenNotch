import SwiftUI

/// Exact Apple MacBook notch & Alcove Dynamic Island silhouette.
/// Given a bounding `rect` of width `bodyWidth + 2 * topCornerRadius`, its vertical walls align
/// precisely to `[minX + topR, maxX - topR]` (exact 179pt on MacBook Air M4 when dormant),
/// while the top concave bezel fillets flare smoothly into the top screen edge at `minY`.
struct NotchShape: Shape {
    var topCornerRadius: CGFloat
    var bottomCornerRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let topR = max(0, min(topCornerRadius, h * 0.45, w * 0.14))
        let botR = max(0, min(bottomCornerRadius, h * 0.52, (w - topR * 2) * 0.48))
        let k: CGFloat = 0.62 // Apple continuous squircle corner tension

        var path = Path()
        // Top-left flush with screen top bezel
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))

        // Top-left concave bezel fillet curving smoothly into the left vertical wall
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + topR, y: rect.minY + topR),
            control: CGPoint(x: rect.minX + topR, y: rect.minY)
        )

        // Left vertical wall
        path.addLine(to: CGPoint(x: rect.minX + topR, y: rect.maxY - botR))

        // Bottom-left continuous Apple corner
        path.addCurve(
            to: CGPoint(x: rect.minX + topR + botR, y: rect.maxY),
            control1: CGPoint(x: rect.minX + topR, y: rect.maxY - botR * (1 - k)),
            control2: CGPoint(x: rect.minX + topR + botR * (1 - k), y: rect.maxY)
        )

        // Bottom horizontal edge
        path.addLine(to: CGPoint(x: rect.maxX - topR - botR, y: rect.maxY))

        // Bottom-right continuous Apple corner
        path.addCurve(
            to: CGPoint(x: rect.maxX - topR, y: rect.maxY - botR),
            control1: CGPoint(x: rect.maxX - topR - botR * (1 - k), y: rect.maxY),
            control2: CGPoint(x: rect.maxX - topR, y: rect.maxY - botR * (1 - k))
        )

        // Right vertical wall
        path.addLine(to: CGPoint(x: rect.maxX - topR, y: rect.minY + topR))

        // Top-right concave bezel fillet curving back into screen top bezel
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.maxX - topR, y: rect.minY)
        )

        path.closeSubpath()
        return path
    }
}
