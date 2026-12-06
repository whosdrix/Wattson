import AppKit
import Combine
import IOKit.pwr_mgt

/// State and actions for the Built-in Display section.
final class ScreenManager: ObservableObject {
    static let shared = ScreenManager()

    // Availability
    @Published private(set) var hasBuiltInDisplay = false
    @Published private(set) var nightShiftAvailable = false
    @Published private(set) var trueToneAvailable = false
    @Published private(set) var autoBrightnessAvailable = false

    // Toggles
    @Published private(set) var nightShiftOn = false
    @Published private(set) var trueToneOn = false
    @Published private(set) var autoBrightnessOn = false
    @Published private(set) var extraDimOn = false
    @Published var dimAmount: Double {
        didSet {
            dimAmount = min(max(dimAmount, Self.dimRange.lowerBound), Self.dimRange.upperBound)
            overlay.amount = dimAmount
            UserDefaults.standard.set(dimAmount, forKey: Keys.dimAmount)
        }
    }

    /// The screen was turned off from Wattson and the Mac is held awake until it comes back.
    @Published private(set) var screenIsOff = false

    static let dimRange: ClosedRange<Double> = 0.1...0.85

    private enum Keys {
        static let dimAmount = "screen.dimAmount"
    }

    private let overlay = DimOverlay()
    private var assertionID: IOPMAssertionID = 0
    private var observers: [NSObjectProtocol] = []

    private init() {
        let saved = UserDefaults.standard.object(forKey: Keys.dimAmount) as? Double
        dimAmount = saved ?? 0.5
        overlay.amount = dimAmount
        observe()
        refresh()
    }

    /// Re-reads every setting from the system. Call when the menu opens.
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

    func openAutoBrightnessSettings() {
        BuiltInDisplay.openDisplaySettings()
    }

    func setExtraDim(_ on: Bool) {
        if on { overlay.show() } else { overlay.hide() }
        extraDimOn = overlay.isShown
    }

    // MARK: Private

    private func observe() {
        let workspace = NSWorkspace.shared.notificationCenter
        observers.append(workspace.addObserver(
            forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.screenIsOff else { return }
                self.releaseSystemAwake()
                self.screenIsOff = false
            }
        })
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        })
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
