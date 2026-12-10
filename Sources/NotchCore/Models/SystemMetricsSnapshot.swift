import Foundation

public enum MemoryPressureLevel: String, Sendable, Equatable {
    case normal
    case elevated
    case critical
}

public enum ThermalLevel: String, Sendable, Equatable {
    case nominal
    case fair
    case serious
    case critical

    public var label: String {
        switch self {
        case .nominal: "Frío"
        case .fair: "Tibio"
        case .serious: "Alto"
        case .critical: "Crítico"
        }
    }

    public init(from processThermalState: ProcessInfo.ThermalState) {
        switch processThermalState {
        case .nominal: self = .nominal
        case .fair: self = .fair
        case .serious: self = .serious
        case .critical: self = .critical
        @unknown default: self = .nominal
        }
    }
}

public struct CPUTickSample: Sendable, Equatable {
    public let user: UInt64
    public let system: UInt64
    public let idle: UInt64
    public let nice: UInt64

    public init(user: UInt64, system: UInt64, idle: UInt64, nice: UInt64) {
        self.user = user
        self.system = system
        self.idle = idle
        self.nice = nice
    }

    public static func usagePercent(previous: CPUTickSample, current: CPUTickSample) -> Double {
        let userDelta = current.user >= previous.user ? current.user - previous.user : 0
        let systemDelta = current.system >= previous.system ? current.system - previous.system : 0
        let idleDelta = current.idle >= previous.idle ? current.idle - previous.idle : 0
        let niceDelta = current.nice >= previous.nice ? current.nice - previous.nice : 0

        let active = userDelta + systemDelta + niceDelta
        let total = active + idleDelta
        guard total > 0 else { return 0 }
        let ratio = (Double(active) / Double(total)) * 100.0
        return min(max(ratio, 0), 100)
    }
}

public struct SystemMetricsSnapshot: Sendable, Equatable {
    public let cpuPercent: Double
    public let memoryUsedBytes: UInt64
    public let memoryTotalBytes: UInt64
    public let memoryPressure: MemoryPressureLevel
    public let batteryPercent: Int?
    public let isCharging: Bool
    public let isOnACPower: Bool
    public let netDownBytesPerSec: Double
    public let netUpBytesPerSec: Double
    public let thermalLevel: ThermalLevel
    public let timestamp: Date

    public init(
        cpuPercent: Double,
        memoryUsedBytes: UInt64,
        memoryTotalBytes: UInt64,
        memoryPressure: MemoryPressureLevel,
        batteryPercent: Int?,
        isCharging: Bool,
        isOnACPower: Bool,
        netDownBytesPerSec: Double,
        netUpBytesPerSec: Double,
        thermalLevel: ThermalLevel,
        timestamp: Date = Date()
    ) {
        self.cpuPercent = min(max(cpuPercent, 0), 100)
        self.memoryUsedBytes = memoryUsedBytes
        self.memoryTotalBytes = max(1, memoryTotalBytes)
        self.memoryPressure = memoryPressure
        self.batteryPercent = batteryPercent.map { min(max($0, 0), 100) }
        self.isCharging = isCharging
        self.isOnACPower = isOnACPower
        self.netDownBytesPerSec = max(0, netDownBytesPerSec)
        self.netUpBytesPerSec = max(0, netUpBytesPerSec)
        self.thermalLevel = thermalLevel
        self.timestamp = timestamp
    }

    public static let empty = SystemMetricsSnapshot(
        cpuPercent: 0,
        memoryUsedBytes: 0,
        memoryTotalBytes: 1,
        memoryPressure: .normal,
        batteryPercent: nil,
        isCharging: false,
        isOnACPower: false,
        netDownBytesPerSec: 0,
        netUpBytesPerSec: 0,
        thermalLevel: .nominal,
        timestamp: .distantPast
    )

    public var memoryUsedGB: Double {
        Double(memoryUsedBytes) / 1_073_741_824.0
    }

    public var memoryTotalGB: Double {
        Double(memoryTotalBytes) / 1_073_741_824.0
    }

    public var memoryPercent: Double {
        min(max((Double(memoryUsedBytes) / Double(memoryTotalBytes)) * 100.0, 0), 100)
    }

    public static func pressureLevel(usedBytes: UInt64, totalBytes: UInt64) -> MemoryPressureLevel {
        guard totalBytes > 0 else { return .normal }
        let ratio = Double(usedBytes) / Double(totalBytes)
        if ratio >= 0.85 { return .critical }
        if ratio >= 0.68 { return .elevated }
        return .normal
    }

    public static func formatByteRate(_ bytesPerSec: Double) -> String {
        let clamped = max(0, bytesPerSec)
        if clamped < 1_024 {
            return String(format: "%.0f B/s", clamped)
        } else if clamped < 1_048_576 {
            return String(format: "%.0f KB/s", clamped / 1_024.0)
        } else {
            return String(format: "%.1f MB/s", clamped / 1_048_576.0)
        }
    }
}

/// Fixed-capacity ring buffer with O(1) appends and zero unbounded heap growth.
public struct MetricRingBuffer<Element: Sendable>: Sendable {
    private var storage: [Element?]
    private var head: Int = 0
    public private(set) var count: Int = 0
    public let capacity: Int

    public init(capacity: Int) {
        let safeCap = max(1, capacity)
        self.capacity = safeCap
        self.storage = Array(repeating: nil, count: safeCap)
    }

    public mutating func append(_ value: Element) {
        storage[head] = value
        head = (head + 1) % capacity
        if count < capacity {
            count += 1
        }
    }

    public var orderedElements: [Element] {
        guard count > 0 else { return [] }
        var result: [Element] = []
        result.reserveCapacity(count)
        let start = count == capacity ? head : 0
        for offset in 0..<count {
            let index = (start + offset) % capacity
            if let value = storage[index] {
                result.append(value)
            }
        }
        return result
    }
}
