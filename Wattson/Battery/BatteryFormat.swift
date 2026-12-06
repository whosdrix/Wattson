import Foundation

/// Number and text formatting shared by the Battery views and alerts.
enum BatteryFormat {
    static func watts(_ value: Double, signed: Bool = false) -> String {
        let magnitude = abs(value)
        let digits = magnitude < 10 ? 1 : 0
        let number = magnitude.formatted(.number.precision(.fractionLength(digits)))
        guard signed, magnitude >= 0.05 else { return "\(number) W" }
        return "\(value > 0 ? "+" : "−")\(number) W"
    }

    static func temperature(_ celsius: Double) -> String {
        Measurement(value: celsius, unit: UnitTemperature.celsius)
            .formatted(.measurement(width: .abbreviated, usage: .weather,
                                    numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    /// "2 hr 5 min", "45 min".
    static func duration(minutes: Int) -> String {
        Duration.seconds(minutes * 60)
            .formatted(.units(allowed: [.hours, .minutes], width: .abbreviated, maximumUnitCount: 2))
    }

    /// The line under the section title, worded like the system battery menu.
    static func status(_ s: BatterySnapshot) -> String {
        if s.isPluggedIn {
            if s.isFullyCharged || s.percent >= 100 { return String(localized: "Fully charged") }
            // The adapter can't cover the load, so the battery drains even though macOS says "charging".
            if s.batteryWatts < -0.5 { return String(localized: "Not charging, the charger can't keep up") }
            if s.isCharging {
                if let minutes = s.minutesToFull {
                    return String(localized: "Charging, \(duration(minutes: minutes)) until full")
                }
                return String(localized: "Charging")
            }
            return String(localized: "Not charging")
        }
        if let minutes = s.minutesToEmpty {
            return String(localized: "\(duration(minutes: minutes)) remaining")
        }
        return String(localized: "Power source: Battery")
    }
}
