import Foundation

/// Battery health as System Settings reports it.
nonisolated struct BatteryHealth: Equatable, Sendable {
    /// "Maximum Capacity" in System Settings › Battery › Battery Health.
    var maximumCapacityPercent: Int?
    /// "Normal" or "Service Recommended".
    var condition: String?
}

/// System Settings derives Maximum Capacity with logic that IOKit doesn't expose,
/// so read it from System Information to show the same number the user sees there.
nonisolated enum BatteryHealthReader {
    static func read() async -> BatteryHealth? {
        let result = await Shell.run("/usr/sbin/system_profiler", ["SPPowerDataType", "-json"])
        guard result.status == 0 else { return nil }
        // Shell merges stderr into the output; skip any warning printed before the JSON.
        guard let start = result.output.firstIndex(of: "{") else { return nil }
        return parse(Data(result.output[start...].utf8))
    }

    static func parse(_ data: Data) -> BatteryHealth? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sections = root["SPPowerDataType"] as? [[String: Any]]
        else { return nil }

        for section in sections {
            guard let info = section["sppower_battery_health_info"] as? [String: Any] else { continue }
            let capacityText = info["sppower_battery_health_maximum_capacity"] as? String ?? ""
            let digits = capacityText.filter(\.isNumber)
            let condition = (info["sppower_battery_health"] as? String).map(displayCondition)
            return BatteryHealth(maximumCapacityPercent: Int(digits), condition: condition)
        }
        return nil
    }

    /// System Information says "Good" where System Settings says "Normal".
    private static func displayCondition(_ raw: String) -> String {
        switch raw.lowercased() {
        case "good", "normal": String(localized: "Normal")
        case "fair", "poor", "check battery", "service battery", "service recommended":
            String(localized: "Service Recommended")
        default: raw
        }
    }
}
