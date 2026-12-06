import Foundation
import IOKit
import IOKit.ps

/// One reading of the internal battery and power adapter.
nonisolated struct BatterySnapshot: Equatable, Sendable {
    /// State of charge, 0–100, as the menu bar shows it.
    var percent: Int
    var isPluggedIn: Bool
    var isCharging: Bool
    var isFullyCharged: Bool

    /// Power flowing into (+) or out of (−) the battery, in watts.
    var batteryWatts: Double
    /// Whole-system power draw, in watts, when the battery gauge reports it.
    var systemWatts: Double?
    /// Power the Mac is taking from the adapter, in watts.
    var adapterWatts: Double?
    /// The adapter's rated output, in watts.
    var chargerRatedWatts: Int?
    var chargerName: String?

    var temperatureCelsius: Double
    var voltage: Double
    var cycleCount: Int
    var designCycleCount: Int?
    /// Design capacity in mAh.
    var designCapacity: Int
    /// Full-charge capacity in mAh, as the gauge currently estimates it.
    var fullChargeCapacity: Int

    /// The system's estimate, in minutes; nil while it is still calculating.
    var minutesToEmpty: Int?
    var minutesToFull: Int?

    var isOnBattery: Bool { !isPluggedIn }

    /// Fallback health figure when System Information can't be read.
    var estimatedMaximumCapacityPercent: Int? {
        guard designCapacity > 0, fullChargeCapacity > 0 else { return nil }
        return min(100, Int((Double(fullChargeCapacity) / Double(designCapacity) * 100).rounded()))
    }
}

/// Reads the AppleSmartBattery registry entry and the IOPowerSources estimates.
nonisolated enum SmartBattery {
    static func read() -> BatterySnapshot? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(service) }

        var unmanaged: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &unmanaged, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let props = unmanaged?.takeRetainedValue() as? [String: Any],
              (props["BatteryInstalled"] as? Bool) ?? true
        else { return nil }

        let current = int(props["CurrentCapacity"]) ?? 0
        let max = int(props["MaxCapacity"]) ?? 100
        let percent = max > 0 ? Swift.min(100, Int((Double(current) / Double(max) * 100).rounded())) : current

        let voltageMV = int(props["Voltage"]) ?? int(props["AppleRawBatteryVoltage"]) ?? 0
        let amperageMA = int(props["InstantAmperage"]) ?? int(props["Amperage"]) ?? 0
        let batteryWatts = Double(voltageMV) * Double(amperageMA) / 1_000_000

        let telemetry = props["PowerTelemetryData"] as? [String: Any]
        let systemLoad = int(telemetry?["SystemLoad"]).flatMap { $0 > 0 ? Double($0) / 1000 : nil }
        let powerIn = int(telemetry?["SystemPowerIn"]).flatMap { $0 > 0 ? Double($0) / 1000 : nil }

        let plugged = (props["ExternalConnected"] as? Bool) ?? false
        let adapter = props["AdapterDetails"] as? [String: Any]
        let adapterWatts = plugged ? int(adapter?["Watts"]).flatMap { $0 > 0 ? $0 : nil } : nil
        let adapterName = plugged ? (adapter?["Name"] as? String) : nil

        let estimates = powerSourceEstimates()

        return BatterySnapshot(
            percent: percent,
            isPluggedIn: plugged,
            isCharging: (props["IsCharging"] as? Bool) ?? false,
            isFullyCharged: (props["FullyCharged"] as? Bool) ?? false,
            batteryWatts: batteryWatts,
            systemWatts: systemLoad,
            adapterWatts: plugged ? powerIn : nil,
            chargerRatedWatts: adapterWatts,
            chargerName: adapterName,
            temperatureCelsius: Double(int(props["Temperature"]) ?? 0) / 100,
            voltage: Double(voltageMV) / 1000,
            cycleCount: int(props["CycleCount"]) ?? 0,
            designCycleCount: int(props["DesignCycleCount9C"]),
            designCapacity: int(props["DesignCapacity"]) ?? 0,
            fullChargeCapacity: int(props["NominalChargeCapacity"]) ?? int(props["AppleRawMaxCapacity"]) ?? 0,
            minutesToEmpty: plugged ? nil : estimates.toEmpty,
            minutesToFull: plugged ? estimates.toFull : nil
        )
    }

    /// The same time estimates the system battery menu shows.
    private static func powerSourceEstimates() -> (toEmpty: Int?, toFull: Int?) {
        var toEmpty: Int?
        let seconds = IOPSGetTimeRemainingEstimate()
        if seconds > 0 { toEmpty = Int(seconds / 60) }

        var toFull: Int?
        if let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
           let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] {
            for source in list {
                guard let desc = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any],
                      desc[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
                else { continue }
                if let minutes = int(desc[kIOPSTimeToFullChargeKey]), minutes > 0 { toFull = minutes }
            }
        }
        return (toEmpty, toFull)
    }

    /// IOKit stores signed values (e.g. a discharging current) as 64-bit patterns.
    private static func int(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber else { return nil }
        return Int(truncatingIfNeeded: number.int64Value)
    }
}
