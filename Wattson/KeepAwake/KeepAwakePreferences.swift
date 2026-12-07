import Foundation

/// Persisted Keep Awake settings.
@Observable
final class KeepAwakePreferences {
    enum Mode: String, CaseIterable, Identifiable {
        /// Display and Mac stay on.
        case displayAndSystem
        /// Mac stays on, the display sleeps on its usual idle timer.
        case systemOnly
        /// Mac stays on, the display turns off after a minute without input.
        case lowEnergy

        var id: Self { self }
        var title: String {
            switch self {
            case .displayAndSystem: "Display Stays On"
            case .systemOnly: "Display Sleeps as Usual"
            case .lowEnergy: "Display Off After 1 Minute"
            }
        }
    }

    @ObservationIgnored private let defaults = UserDefaults.standard

    var mode: Mode { didSet { defaults.set(mode.rawValue, forKey: "keepAwake.mode") } }
    /// Bundle identifiers that keep the Mac awake while running.
    var triggerApps: [String] { didSet { defaults.set(triggerApps, forKey: "keepAwake.triggerApps") } }
    var awakeOnPower: Bool { didSet { defaults.set(awakeOnPower, forKey: "keepAwake.awakeOnPower") } }
    var batteryCutoffEnabled: Bool { didSet { defaults.set(batteryCutoffEnabled, forKey: "keepAwake.cutoffEnabled") } }
    var batteryCutoffPercent: Int { didSet { defaults.set(batteryCutoffPercent, forKey: "keepAwake.cutoffPercent") } }
    var closedLid: Bool { didSet { defaults.set(closedLid, forKey: "keepAwake.closedLid") } }
    var customMinutes: Int { didSet { defaults.set(customMinutes, forKey: "keepAwake.customMinutes") } }

    init() {
        defaults.register(defaults: [
            "keepAwake.cutoffEnabled": true,
            "keepAwake.cutoffPercent": 10,
            "keepAwake.customMinutes": 90,
            "keepAwake.closedLid": true,
        ])
        mode = Mode(rawValue: defaults.string(forKey: "keepAwake.mode") ?? "") ?? .displayAndSystem
        triggerApps = defaults.stringArray(forKey: "keepAwake.triggerApps") ?? []
        awakeOnPower = defaults.bool(forKey: "keepAwake.awakeOnPower")
        batteryCutoffEnabled = defaults.bool(forKey: "keepAwake.cutoffEnabled")
        batteryCutoffPercent = defaults.integer(forKey: "keepAwake.cutoffPercent")
        closedLid = defaults.bool(forKey: "keepAwake.closedLid")
        customMinutes = defaults.integer(forKey: "keepAwake.customMinutes")
    }
}
