import AppKit

/// Battery module: live power readings, health, apps using energy, Low Power Mode and alerts.
@Observable
final class BatteryManager {
    let prefs = BatteryPreferences()

    private(set) var snapshot: BatterySnapshot?
    private(set) var health: BatteryHealth?
    /// Apps drawing noticeable power, highest first.
    private(set) var energyApps: [AppEnergyUsage] = []
    private(set) var isLowPowerModeOn = ProcessInfo.processInfo.isLowPowerModeEnabled
    private(set) var isChangingLowPowerMode = false
    private(set) var lowPowerError: String?

    var hasBattery: Bool { snapshot != nil }

    /// Apps under this draw are left out, like the system's "Using Significant Energy" list.
    static let significantWatts = 0.1
    static let maxApps = 5

    @ObservationIgnored private let power: PowerSourceObserver
    @ObservationIgnored private let sampler = EnergySampler()
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private var energyTask: Task<Void, Never>?
    @ObservationIgnored private var lastHealthRead: Date?
    @ObservationIgnored private var visibleCount = 0
    @ObservationIgnored private var started = false

    // Alert state. Each alert fires once per crossing.
    @ObservationIgnored private var lowAlertArmed = true
    @ObservationIgnored private var fullAlertArmed = true
    @ObservationIgnored private var autoLowPowerArmed = true

    init(power: PowerSourceObserver) {
        self.power = power
    }

    func start() {
        guard !started else { return }
        started = true

        power.onChange { [weak self] in self?.refresh() }
        NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.isLowPowerModeOn = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
        }

        refresh()
        restartLoops()
    }

    /// Call from the menu section's `onAppear`/`onDisappear` to refresh faster while it is on screen.
    func setVisible(_ visible: Bool) {
        visibleCount = max(0, visibleCount + (visible ? 1 : -1))
        if visible { refresh() }
        restartLoops()
    }

    private var isVisible: Bool { visibleCount > 0 }

    // MARK: Readings

    func refresh() {
        let previous = snapshot
        let next = SmartBattery.read()
        snapshot = next
        isLowPowerModeOn = ProcessInfo.processInfo.isLowPowerModeEnabled
        if let next { evaluateAlerts(previous: previous, current: next) }
        refreshHealthIfStale()
    }

    private func refreshHealthIfStale() {
        guard snapshot != nil else { return }
        if let lastHealthRead, Date.now.timeIntervalSince(lastHealthRead) < 30 * 60 { return }
        lastHealthRead = .now
        Task {
            if let value = await BatteryHealthReader.read() { health = value }
        }
    }

    private func restartLoops() {
        guard started else { return }
        let visible = isVisible
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(visible ? 2 : 30))
                guard !Task.isCancelled else { return }
                self?.refresh()
            }
        }
        energyTask?.cancel()
        energyTask = Task { [weak self, sampler] in
            while !Task.isCancelled {
                let watts = await sampler.sample()
                guard !Task.isCancelled else { return }
                self?.updateEnergyApps(watts)
                try? await Task.sleep(for: .seconds(visible ? 3 : 60))
            }
        }
    }

    private func updateEnergyApps(_ watts: [pid_t: Double]) {
        let me = ProcessInfo.processInfo.processIdentifier
        energyApps = watts
            .filter { $0.value >= Self.significantWatts && $0.key != me }
            .compactMap { pid, w -> AppEnergyUsage? in
                guard let app = NSRunningApplication(processIdentifier: pid),
                      app.activationPolicy == .regular,
                      let name = app.localizedName
                else { return nil }
                return AppEnergyUsage(id: pid, name: name, icon: app.icon, watts: w)
            }
            .sorted { $0.watts > $1.watts }
            .prefix(Self.maxApps)
            .map { $0 }
    }

    // MARK: Low Power Mode

    func setLowPowerMode(_ on: Bool) {
        Task { await changeLowPowerMode(on, automatic: false) }
    }

    private func changeLowPowerMode(_ on: Bool, automatic: Bool) async {
        guard !isChangingLowPowerMode else { return }
        isChangingLowPowerMode = true
        lowPowerError = nil
        defer { isChangingLowPowerMode = false }
        do {
            // Automatic changes never pop an admin prompt out of nowhere; they need the helper.
            try await Privileged.pmset(["-a", "lowpowermode", on ? "1" : "0"], interactive: !automatic)
            if !automatic { prefs.lowPowerTurnedOnByWattson = false }
        } catch Privileged.Failure.cancelled {
            // The user dismissed the admin prompt; nothing changed.
        } catch {
            lowPowerError = automatic
                ? String(localized: "Wattson couldn't change Low Power Mode automatically. Install the administrator helper in Settings › General.")
                : error.localizedDescription
            if automatic {
                Notifier.post(id: "battery.autoLowPowerFailed",
                              title: String(localized: "Low Power Mode not changed"),
                              body: lowPowerError ?? "")
            }
        }
        // pmset returns before powerd posts the change.
        try? await Task.sleep(for: .milliseconds(300))
        isLowPowerModeOn = ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    // MARK: Alerts

    private func evaluateAlerts(previous: BatterySnapshot?, current: BatterySnapshot) {
        // On the first reading only set up state, so relaunching never repeats an alert.
        guard let previous else {
            lowAlertArmed = !(current.isOnBattery && current.percent <= prefs.lowPercent)
            fullAlertArmed = !(current.isPluggedIn && current.percent >= prefs.fullPercent)
            autoLowPowerArmed = !(current.isOnBattery && current.percent <= prefs.autoLowPowerPercent)
            return
        }

        let unplugged = previous.isPluggedIn && current.isOnBattery
        let pluggedIn = previous.isOnBattery && current.isPluggedIn

        if unplugged, prefs.notifyUnplugged {
            Notifier.post(id: "battery.unplugged",
                          title: String(localized: "Power adapter disconnected"),
                          body: unpluggedBody(current))
        }

        // Low battery.
        if current.isPluggedIn || current.percent > prefs.lowPercent {
            lowAlertArmed = true
        } else if lowAlertArmed {
            lowAlertArmed = false
            if prefs.notifyLow {
                Notifier.post(id: "battery.low",
                              title: String(localized: "Low battery"),
                              body: String(localized: "\(current.percent)% remaining. Connect your Mac to power soon."))
            }
        }

        // Charged.
        if current.isOnBattery || current.percent < prefs.fullPercent - 2 {
            fullAlertArmed = true
        } else if pluggedIn {
            fullAlertArmed = false  // Plugged in already charged: nothing to announce.
        } else if fullAlertArmed, current.percent >= prefs.fullPercent {
            fullAlertArmed = false
            if prefs.notifyFull {
                Notifier.post(id: "battery.full",
                              title: String(localized: "Battery charged"),
                              body: String(localized: "Your Mac is charged to \(current.percent)%."))
            }
        }

        // Low Power Mode by level.
        if current.isPluggedIn || current.percent > prefs.autoLowPowerPercent {
            autoLowPowerArmed = true
        } else if autoLowPowerArmed, prefs.autoLowPower {
            autoLowPowerArmed = false
            if !isLowPowerModeOn {
                Task {
                    await changeLowPowerMode(true, automatic: true)
                    guard isLowPowerModeOn else { return }
                    prefs.lowPowerTurnedOnByWattson = true
                    Notifier.post(id: "battery.autoLowPower",
                                  title: String(localized: "Low Power Mode turned on"),
                                  body: String(localized: "Battery reached \(current.percent)%."))
                }
            }
        }

        if current.isPluggedIn, prefs.autoLowPowerOffOnPower, prefs.lowPowerTurnedOnByWattson {
            prefs.lowPowerTurnedOnByWattson = false
            if isLowPowerModeOn {
                Task { await changeLowPowerMode(false, automatic: true) }
            }
        }
    }

    private func unpluggedBody(_ s: BatterySnapshot) -> String {
        if let minutes = s.minutesToEmpty {
            return String(localized: "\(s.percent)%, about \(BatteryFormat.duration(minutes: minutes)) remaining.")
        }
        return String(localized: "Running on battery at \(s.percent)%.")
    }
}
