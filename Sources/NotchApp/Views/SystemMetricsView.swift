import NotchCore
import SwiftUI

/// Pure-obsidian Alcove M4 System Telemetry canvas (zero boxy cards).
struct SystemMetricsView: View {
    let metrics: SystemMetricsSnapshot
    let cpuHistory: [Double]

    var body: some View {
        HStack(spacing: 16) {
            // Left: Live 60s M4 CPU Sparkline directly on pure obsidian
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text("CPU M4")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(NotchTokens.textTertiary)
                        .tracking(0.6)
                    Spacer()
                    Text(String(format: "%.1f%%", metrics.cpuPercent))
                        .font(NotchTokens.metricLargeFont)
                        .foregroundStyle(NotchTokens.textPrimary)
                }

                SparklineCanvas(
                    values: cpuHistory,
                    lineColor: NotchTokens.resourceColor(percent: metrics.cpuPercent)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                HStack(spacing: 5) {
                    Circle()
                        .fill(NotchTokens.thermalColor(metrics.thermalLevel))
                        .frame(width: 5.5, height: 5.5)
                    Text("Térmica: \(metrics.thermalLevel.label)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(NotchTokens.textSecondary)
                    Spacer()
                    Text("60 s")
                        .font(.system(size: 9.5, weight: .medium, design: .rounded).monospacedDigit())
                        .foregroundStyle(NotchTokens.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Rectangle()
                .fill(NotchTokens.subtleSeparator)
                .frame(width: 0.5)
                .padding(.vertical, 4)

            // Right: Clean unboxed Memory, Network & Power stack
            VStack(alignment: .leading, spacing: 11) {
                // Memory hairline gauge
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("MEMORIA")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(NotchTokens.textTertiary)
                            .tracking(0.6)
                        Spacer()
                        Text(String(format: "%.1f / %.0f GB", metrics.memoryUsedGB, metrics.memoryTotalGB))
                            .font(NotchTokens.metricFont)
                            .foregroundStyle(NotchTokens.textPrimary)
                    }

                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.14))
                            Capsule()
                                .fill(NotchTokens.pressureColor(metrics.memoryPressure))
                                .frame(width: max(4, proxy.size.width * (metrics.memoryPercent / 100.0)))
                        }
                    }
                    .frame(height: 4)
                }

                // Network & Power
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("RED")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(NotchTokens.textTertiary)
                            .tracking(0.6)
                        Text("↓ \(SystemMetricsSnapshot.formatByteRate(metrics.netDownBytesPerSec))")
                            .font(.system(size: 10.5, weight: .medium, design: .rounded).monospacedDigit())
                            .foregroundStyle(NotchTokens.textPrimary)
                        Text("↑ \(SystemMetricsSnapshot.formatByteRate(metrics.netUpBytesPerSec))")
                            .font(.system(size: 10, weight: .regular, design: .rounded).monospacedDigit())
                            .foregroundStyle(NotchTokens.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("ENERGÍA")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(NotchTokens.textTertiary)
                            .tracking(0.6)
                        if let battery = metrics.batteryPercent {
                            HStack(spacing: 3) {
                                Text("\(battery)%")
                                    .font(NotchTokens.metricFont)
                                    .foregroundStyle(NotchTokens.textPrimary)
                                if metrics.isCharging {
                                    Image(systemName: "bolt.fill")
                                        .font(.system(size: 9))
                                        .foregroundStyle(NotchTokens.systemGreen)
                                }
                            }
                            Text(metrics.isCharging ? "Cargando" : (metrics.isOnACPower ? "Corriente" : "Batería"))
                                .font(.system(size: 10, weight: .regular))
                                .foregroundStyle(NotchTokens.textSecondary)
                        } else {
                            Text("AC")
                                .font(NotchTokens.metricFont)
                                .foregroundStyle(NotchTokens.textPrimary)
                        }
                    }
                    .frame(width: 68, alignment: .leading)
                }
            }
            .frame(width: 176)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
