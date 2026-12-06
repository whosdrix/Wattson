import AppKit
import IOKit.pwr_mgt

/// State and actions for the Built-in Display section.
@Observable
final class ScreenManager {
    // Availability
    private(set) var hasBuiltInDisplay = false
    private(set) var nightShiftAvailable = false
    private(set) var trueToneAvailable = false
    private(set) var autoBrightnessAvailable = false

    // Current state
    private(set) var nightShiftOn = false
    private(set) var trueToneOn = false
    private(set) var autoBrightnessOn = false
    private(set) var extraDimOn = false

    /// How dark Extra Dim makes the screen, 0.1 (slight) to 0.85 (very dark). Saved between launches.
    var dimAmount: Double {
        didSet {
            let clamped = min(max(dimAmount, Self.dimRange.lowerBound), Self.dimRange.upperBound)
            if clamped != dimAmount { dimAmount = clamped; return }
            overlay.amount = dimAmount
            UserDefaults.standard.set(dimAmount, forKey: Keys.dimAmount)
        }
    }

    /// The screen was turned off from Wattson; the Mac is held awake until the screen comes back.
    private(set) var screenIsOff = false

    static let dimRange: ClosedRange<Double> = 0.1...0.85

    private enum Keys {
        static let dimAmount = "screen.dimAmount"
    }

    @ObservationIgnored private let overlay = DimOverlay()
    @ObservationIgnored private var assertionID: IOPMAssertionID = 0
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    init() {
        let saved = UserDefaults.standard.object(forKey: Keys.dimAmount) as? Double
        dimAmount = saved ?? 0.5
        overlay.amount = dimAmount
    }

    func start() {
        guard observers.isEmpty else { return }
        let workspace = NSWorkspace.shared.notificationCenter
        observers.append(workspace.addObserver(
            forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.screenDidWake() }
        })
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        })
        refresh()
    }

    /// Re-reads every setting from the system. The menu calls this each time it opens,
    /// since Night Shift and True Tone can also change in Control Center or on a schedule.
    func refresh() {
        hasBuiltInDisplay = BuiltInDisplay.displayID != nil
        nightShiftAvailable = WSNightShiftAvailable()
        nightShiftOn = nightShiftAvailable && WSNightShiftEnabled()
        trueToneAvailable = WSTrueToneAvailable()
        trueToneOn = trueToneAvailable && WSTrueToneEnabled()
        autoBrightnessAvailable = BuiltInDisplay.autoBrightnessAvailable
        autoBrightnessOn = autoBrightnessAvailable && BuiltInDisplay.autoBrightnessEnabled
        extraDimOn = overlay.isShown
    }

    // MARK: Actions

    /// Puts the display to sleep while the Mac keeps running. Any key or click wakes it.
    func turnScreenOff() {
        holdSystemAwake()
        screenIsOff = true
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        task.arguments = ["displaysleepnow"]
        do {
            try task.run()
        } catch {
            releaseSystemAwake()
            screenIsOff = false
        }
    }

    func lockScreen() {
        if !WSLockScreen() {
            // Fallback: the screen saver locks when a password is required after it starts.
            startScreenSaver()
        }
    }

    func startScreenSaver() {
        let url = URL(fileURLWithPath: "/System/Library/CoreServices/ScreenSaverEngine.app")
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    func setNightShift(_ on: Bool) {
        _ = WSNightShiftSetEnabled(on)
        nightShiftOn = WSNightShiftEnabled()
    }

    func setTrueTone(_ on: Bool) {
        _ = WSTrueToneSetEnabled(on)
        trueToneOn = WSTrueToneEnabled()
    }

    func setExtraDim(_ on: Bool) {
        if on { overlay.show() } else { overlay.hide() }
        extraDimOn = overlay.isShown
    }

    /// Automatic brightness can only be changed in System Settings (see BuiltInDisplay).
    func openDisplaySettings() {
        BuiltInDisplay.openDisplaySettings()
    }

    // MARK: Private

    private func screenDidWake() {
        guard screenIsOff else { return }
        releaseSystemAwake()
        screenIsOff = false
    }

    private func holdSystemAwake() {
        guard assertionID == 0 else { return }
        IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Wattson: screen turned off, Mac keeps running" as CFString,
            &assertionID
        )
    }

    private func releaseSystemAwake() {
        guard assertionID != 0 else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
    }
}
