import Darwin
import Foundation
import IOKit.ps

/// Native Darwin/Mach/IOKit telemetry monitor designed for Apple Silicon M4 efficiency cores.
/// Uses adaptive `DispatchSourceTimer` with generous kernel timer coalescing (leeway)
/// and guarantees zero memory leaks via explicit `vm_deallocate` and `freeifaddrs`.
public final class SystemMonitorService: SystemTelemetryProviding, @unchecked Sendable {
    private let queue = DispatchQueue(label: "dev.fcojrdzs.notch.telemetry", qos: .utility)
    private let totalMemoryBytes: UInt64
    private let pageSize: UInt64

    private var timer: DispatchSourceTimer?
    private var continuation: AsyncStream<SystemMetricsSnapshot>.Continuation?
    private var samplingMode: TelemetrySamplingMode = .ambient

    private var previousCPU: CPUTickSample?
    private var previousNetBytes: (rx: UInt64, tx: UInt64, time: Date)?

    public init() {
        var memSize: UInt64 = 0
        var size = MemoryLayout<UInt64>.size
        if sysctlbyname("hw.memsize", &memSize, &size, nil, 0) == 0 && memSize > 0 {
            self.totalMemoryBytes = memSize
        } else {
            self.totalMemoryBytes = ProcessInfo.processInfo.physicalMemory
        }

        var vmPageSize: vm_size_t = 0
        if host_page_size(mach_host_self(), &vmPageSize) == KERN_SUCCESS && vmPageSize > 0 {
            self.pageSize = UInt64(vmPageSize)
        } else {
            self.pageSize = 16_384 // Apple Silicon default
        }
    }

    deinit {
        timer?.cancel()
        timer = nil
    }

    public func metricsStream() -> AsyncStream<SystemMetricsSnapshot> {
        AsyncStream(bufferingPolicy: .bufferingNewest(2)) { [weak self] continuation in
            guard let self else {
                continuation.finish()
                return
            }

            self.queue.async { [weak self] in
                guard let self else { return }
                self.continuation = continuation
                self.previousCPU = Self.readCPUTicks()
                self.previousNetBytes = Self.readNetworkBytes().map { ($0.rx, $0.tx, Date()) }
                self.emitSample()
                self.reconfigureTimer()
            }

            continuation.onTermination = { [weak self] _ in
                guard let strongSelf = self else { return }
                strongSelf.queue.async {
                    strongSelf.timer?.cancel()
                    strongSelf.timer = nil
                    strongSelf.continuation = nil
                }
            }
        }
    }

    public func setSamplingMode(_ mode: TelemetrySamplingMode) async {
        await withCheckedContinuation { cont in
            queue.async { [weak self] in
                guard let self else {
                    cont.resume()
                    return
                }
                if self.samplingMode != mode {
                    self.samplingMode = mode
                    self.reconfigureTimer()
                    if mode == .expanded {
                        self.emitSample()
                    }
                }
                cont.resume()
            }
        }
    }

    // MARK: - Adaptive Timer

    private func reconfigureTimer() {
        timer?.cancel()
        timer = nil

        guard continuation != nil, samplingMode != .paused else { return }

        let intervalNs = UInt64(samplingMode.intervalSeconds * 1_000_000_000)
        let leewayMs = samplingMode.leewayMilliseconds

        let source = DispatchSource.makeTimerSource(queue: queue)
        source.schedule(
            deadline: .now() + .nanoseconds(Int(intervalNs)),
            repeating: .nanoseconds(Int(intervalNs)),
            leeway: .milliseconds(leewayMs)
        )
        source.setEventHandler { [weak self] in
            self?.emitSample()
        }
        source.resume()
        timer = source
    }

    private func emitSample() {
        guard let continuation else { return }
        let now = Date()

        let cpuPercent: Double
        if let currentTicks = Self.readCPUTicks() {
            if let prev = previousCPU {
                cpuPercent = CPUTickSample.usagePercent(previous: prev, current: currentTicks)
            } else {
                cpuPercent = 0
            }
            previousCPU = currentTicks
        } else {
            cpuPercent = 0
        }

        let usedMem = readUsedMemoryBytes()
        let pressure = SystemMetricsSnapshot.pressureLevel(usedBytes: usedMem, totalBytes: totalMemoryBytes)
        let battery = Self.readBatteryState()

        var downRate: Double = 0
        var upRate: Double = 0
        if let currentNet = Self.readNetworkBytes() {
            if let prevNet = previousNetBytes {
                let elapsed = now.timeIntervalSince(prevNet.time)
                if elapsed > 0.1 {
                    let rxDelta = currentNet.rx >= prevNet.rx ? currentNet.rx - prevNet.rx : 0
                    let txDelta = currentNet.tx >= prevNet.tx ? currentNet.tx - prevNet.tx : 0
                    downRate = Double(rxDelta) / elapsed
                    upRate = Double(txDelta) / elapsed
                }
            }
            previousNetBytes = (currentNet.rx, currentNet.tx, now)
        }

        let thermal = ThermalLevel(from: ProcessInfo.processInfo.thermalState)

        let snapshot = SystemMetricsSnapshot(
            cpuPercent: cpuPercent,
            memoryUsedBytes: usedMem,
            memoryTotalBytes: totalMemoryBytes,
            memoryPressure: pressure,
            batteryPercent: battery.percent,
            isCharging: battery.isCharging,
            isOnACPower: battery.isOnAC,
            netDownBytesPerSec: downRate,
            netUpBytesPerSec: upRate,
            thermalLevel: thermal,
            timestamp: now
        )
        continuation.yield(snapshot)
    }

    // MARK: - Low-Level Readers

    private static func readCPUTicks() -> CPUTickSample? {
        var numCPUs: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var numCPUInfo: mach_msg_type_number_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &numCPUs,
            &cpuInfo,
            &numCPUInfo
        )
        guard result == KERN_SUCCESS, let info = cpuInfo else { return nil }

        defer {
            let byteCount = vm_size_t(MemoryLayout<integer_t>.stride * Int(numCPUInfo))
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), byteCount)
        }

        var user: UInt64 = 0
        var system: UInt64 = 0
        var idle: UInt64 = 0
        var nice: UInt64 = 0

        let strideCount = Int(CPU_STATE_MAX)
        for core in 0..<Int(numCPUs) {
            let base = core * strideCount
            user &+= UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_USER)]))
            system &+= UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)]))
            idle &+= UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)]))
            nice &+= UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)]))
        }

        return CPUTickSample(user: user, system: system, idle: idle, nice: nice)
    }

    private func readUsedMemoryBytes() -> UInt64 {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }

        // Matches macOS Activity Monitor formula: App (internal - purgeable) + Wired + Compressed
        let internalPages = UInt64(stats.internal_page_count)
        let purgeablePages = UInt64(stats.purgeable_count)
        let appPages = internalPages >= purgeablePages ? (internalPages - purgeablePages) : 0
        let wiredPages = UInt64(stats.wire_count)
        let compressedPages = UInt64(stats.compressor_page_count)
        return (appPages + wiredPages + compressedPages) * pageSize
    }

    private static func readNetworkBytes() -> (rx: UInt64, tx: UInt64)? {
        var ifaddrPointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPointer) == 0, let firstAddr = ifaddrPointer else {
            return nil
        }
        defer { freeifaddrs(firstAddr) }

        var totalRX: UInt64 = 0
        var totalTX: UInt64 = 0

        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let addr = cursor {
            defer { cursor = addr.pointee.ifa_next }
            guard let sockAddr = addr.pointee.ifa_addr,
                  sockAddr.pointee.sa_family == UInt8(AF_LINK),
                  let namePtr = addr.pointee.ifa_name,
                  let dataPtr = addr.pointee.ifa_data
            else { continue }

            let flags = Int32(addr.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isRunning = (flags & IFF_RUNNING) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            guard isUp && isRunning && !isLoopback else { continue }

            let name = String(cString: namePtr)
            guard name.hasPrefix("en") else { continue }

            let ifData = dataPtr.assumingMemoryBound(to: if_data.self).pointee
            totalRX &+= UInt64(ifData.ifi_ibytes)
            totalTX &+= UInt64(ifData.ifi_obytes)
        }

        return (totalRX, totalTX)
    }

    private static func readBatteryState() -> (percent: Int?, isCharging: Bool, isOnAC: Bool) {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else {
            return (nil, false, false)
        }

        for source in list {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  let current = description[kIOPSCurrentCapacityKey as String] as? Int,
                  let maxCap = description[kIOPSMaxCapacityKey as String] as? Int,
                  maxCap > 0
            else { continue }

            let percent = Int((Double(current) / Double(maxCap) * 100.0).rounded())
            let isCharging = (description[kIOPSIsChargingKey as String] as? Bool) ?? false
            let powerSource = description[kIOPSPowerSourceStateKey as String] as? String
            let isOnAC = (powerSource == (kIOPSACPowerValue as String))
            return (percent, isCharging, isOnAC)
        }

        return (nil, false, false)
    }
}
