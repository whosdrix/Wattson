import Foundation

/// Persisted Keep Awake settings.
@Observable
final class KeepAwakePreferences {
    enum Mode: String, CaseIterable, Identifiable {
        case displayAndSystem
        case systemOnly

        var id: Self { self }
        var title: String {
            switch self {
            case .displayAndSystem: "Display and system"
            case .systemOnly: "System only"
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
