import Foundation

/// Persisted Battery settings.
@Observable
final class BatteryPreferences {
    @ObservationIgnored private let defaults = UserDefaults.standard

    var notifyUnplugged: Bool { didSet { defaults.set(notifyUnplugged, forKey: "battery.notifyUnplugged") } }
    var notifyLow: Bool { didSet { defaults.set(notifyLow, forKey: "battery.notifyLow") } }
    var lowPercent: Int { didSet { defaults.set(lowPercent, forKey: "battery.lowPercent") } }
    var notifyFull: Bool { didSet { defaults.set(notifyFull, forKey: "battery.notifyFull") } }
    var fullPercent: Int { didSet { defaults.set(fullPercent, forKey: "battery.fullPercent") } }

    /// Turn Low Power Mode on when the battery falls to `autoLowPowerPercent`.
    var autoLowPower: Bool { didSet { defaults.set(autoLowPower, forKey: "battery.autoLowPower") } }
    var autoLowPowerPercent: Int { didSet { defaults.set(autoLowPowerPercent, forKey: "battery.autoLowPowerPercent") } }
    /// Turn it off again on power, but only when Wattson turned it on.
    var autoLowPowerOffOnPower: Bool { didSet { defaults.set(autoLowPowerOffOnPower, forKey: "battery.autoLowPowerOffOnPower") } }

    /// Wattson turned Low Power Mode on automatically and has not turned it off yet.
    var lowPowerTurnedOnByWattson: Bool {
        didSet { defaults.set(lowPowerTurnedOnByWattson, forKey: "battery.lowPowerByWattson") }
    }

    static let lowChoices = [5, 10, 15, 20, 25, 30, 40, 50]
    static let fullChoices = [80, 85, 90, 95, 100]

    init() {
        defaults.register(defaults: [
            "battery.notifyUnplugged": false,
            "battery.notifyLow": true,
            "battery.lowPercent": 20,
            "battery.notifyFull": false,
            "battery.fullPercent": 100,
            "battery.autoLowPower": false,
            "battery.autoLowPowerPercent": 20,
            "battery.autoLowPowerOffOnPower": true,
        ])
        notifyUnplugged = defaults.bool(forKey: "battery.notifyUnplugged")
        notifyLow = defaults.bool(forKey: "battery.notifyLow")
        lowPercent = defaults.integer(forKey: "battery.lowPercent")
        notifyFull = defaults.bool(forKey: "battery.notifyFull")
        fullPercent = defaults.integer(forKey: "battery.fullPercent")
        autoLowPower = defaults.bool(forKey: "battery.autoLowPower")
        autoLowPowerPercent = defaults.integer(forKey: "battery.autoLowPowerPercent")
        autoLowPowerOffOnPower = defaults.bool(forKey: "battery.autoLowPowerOffOnPower")
        lowPowerTurnedOnByWattson = defaults.bool(forKey: "battery.lowPowerByWattson")
    }
}
