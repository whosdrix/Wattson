import AppKit
import Darwin

/// An app and the power its processes drew over the last sample.
struct AppEnergyUsage: Identifiable, Equatable {
    let id: pid_t
    let name: String
    let icon: NSImage?
    /// Smoothed CPU energy use in watts, helpers included.
    let watts: Double
}

/// Samples per-process energy counters (`ri_energy_nj`) and charges each process
/// to the app responsible for it, the way Activity Monitor groups helpers.
actor EnergySampler {
    private var lastEnergy: [pid_t: UInt64] = [:]
    private var lastSample: ContinuousClock.Instant?
    private var smoothed: [pid_t: Double] = [:]

    /// Returns watts per responsible pid, smoothed across samples.
    /// The first call only primes the counters and returns an empty result.
    func sample() -> [pid_t: Double] {
        let now = ContinuousClock.now
        var energy: [pid_t: UInt64] = [:]
        for pid in Self.allPids() {
            if let nj = Self.energyNanojoules(pid) { energy[pid] = nj }
        }

        defer {
            lastEnergy = energy
            lastSample = now
        }
        guard let lastSample else { return [:] }
        let elapsed = (now - lastSample) / .seconds(1)
        guard elapsed > 0.2 else { return smoothed }

        var watts: [pid_t: Double] = [:]
        for (pid, nj) in energy {
            guard let previous = lastEnergy[pid], nj >= previous else { continue }
            let w = Double(nj - previous) / 1e9 / elapsed
            guard w > 0 else { continue }
            watts[WSResponsiblePid(pid), default: 0] += w
        }

        var next: [pid_t: Double] = [:]
        for pid in Set(watts.keys).union(smoothed.keys) {
            let value = 0.5 * (watts[pid] ?? 0) + 0.5 * (smoothed[pid] ?? watts[pid] ?? 0)
            if value > 0.001 { next[pid] = value }
        }
        smoothed = next
        return next
    }

    private static func allPids() -> [pid_t] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) + 64)
        let filled = pids.withUnsafeMutableBytes { proc_listallpids($0.baseAddress, Int32($0.count)) }
        return Array(pids.prefix(Int(max(0, filled))))
    }

    private static func energyNanojoules(_ pid: pid_t) -> UInt64? {
        var info = rusage_info_v6()
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V6, $0)
            }
        }
        return result == 0 ? info.ri_energy_nj : nil
    }
}
