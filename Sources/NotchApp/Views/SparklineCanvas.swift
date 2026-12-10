import SwiftUI

/// Lightweight Metal-accelerated SwiftUI Canvas sparkline for 60-second CPU history.
/// Only rendered inside `.expanded(.system)` so idle cost is strictly 0%.
struct SparklineCanvas: View {
    let values: [Double]
    let lineColor: Color

    var body: some View {
        Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: false) { context, size in
            guard size.width > 2, size.height > 2 else { return }

            // Subtle baseline gridline at 50%
            var midLine = Path()
            midLine.move(to: CGPoint(x: 0, y: size.height * 0.5))
            midLine.addLine(to: CGPoint(x: size.width, y: size.height * 0.5))
            context.stroke(midLine, with: .color(.white.opacity(0.06)), lineWidth: 0.5)

            let samples = values.isEmpty ? [0.0, 0.0] : (values.count == 1 ? [values[0], values[0]] : values)
            let count = samples.count
            let stepX = size.width / CGFloat(max(1, count - 1))
            let topPad: CGFloat = 3
            let usableHeight = max(1, size.height - topPad * 2)

            var strokePath = Path()
            var fillPath = Path()

            for (idx, value) in samples.enumerated() {
                let normalized = min(max(value / 100.0, 0), 1)
                let x = CGFloat(idx) * stepX
                let y = size.height - topPad - CGFloat(normalized) * usableHeight
                let point = CGPoint(x: x, y: y)

                if idx == 0 {
                    strokePath.move(to: point)
                    fillPath.move(to: CGPoint(x: x, y: size.height))
                    fillPath.addLine(to: point)
                } else {
                    strokePath.addLine(to: point)
                    fillPath.addLine(to: point)
                }
            }

            fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
            fillPath.closeSubpath()

            let gradient = Gradient(colors: [
                lineColor.opacity(0.24),
                lineColor.opacity(0.01),
            ])
            context.fill(
                fillPath,
                with: .linearGradient(
                    gradient,
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )
            context.stroke(
                strokePath,
                with: .color(lineColor.opacity(0.92)),
                style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
            )
        }
    }
}
