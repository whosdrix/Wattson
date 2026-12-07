import AppKit
import CoreGraphics

/// Decides whether the Mac should stay awake and holds the matching power assertion.
///
/// Sources, in priority order: a manual session (indefinite, timed, or until an app quits),
/// a chosen app being open, or the Mac being on power. A battery cutoff ends sessions and
/// pauses the automatic sources while the charge is at or below the set level on battery.
@Observable
final class KeepAwakeController {
    enum End: Equatable {
        case indefinite
        case until(Date)
        case appQuits(pid: pid_t, name: String)
    }

    struct Session: Equatable {
        let end: End
        let started: Date
    }

    enum Reason: Equatable {
        case manual(Session)
        case apps([String])
        case power
    }

    enum ClosedLidStatus: Equatable {
        case off
        case on
        case working
        case needsHelper
        case failed(String)
    }

    let prefs = KeepAwakePreferences()
    private let power: PowerSourceObserver

    private(set) var session: Session?
    /// Display names of chosen apps that are running now.
    private(set) var runningTriggerApps: [String] = []
    private(set) var closedLidStatus: ClosedLidStatus = .off

    @ObservationIgnored private let assertion = PowerAssertion()
    @ObservationIgnored private var endTimer: Timer?
    @ObservationIgnored private var lastPercent: Int?
    @ObservationIgnored private var lastOnAC = true
    @ObservationIgnored private var lidTask: Task<Void, Never>?
    @ObservationIgnored private let lidAppliedKey = "keepAwake.closedLidApplied"
    @ObservationIgnored private let sleepGuard = SleepGuard()
    @ObservationIgnored private var idleTimer: Timer?

    /// Seconds without keyboard, mouse or trackpad input before low-energy mode turns the display off.
    static let lowEnergyIdleSeconds: TimeInterval = 60

    init(power: PowerSourceObserver) {
        self.power = power
    }

    // MARK: State

    var reason: Reason? {
        if let session { return .manual(session) }
        if autoSuppressed { return nil }
        if !runningTriggerApps.isEmpty { return .apps(runningTriggerApps) }
        if prefs.awakeOnPower && power.onAC && power.hasBattery { return .power }
        return nil
    }

    var isActive: Bool { reason != nil }

    /// True while on battery at or below the cutoff level.
    var autoSuppressed: Bool {
        guard prefs.batteryCutoffEnabled, !power.onAC, let percent = power.percent else { return false }
        return percent <= prefs.batteryCutoffPercent
    }

    // MARK: Lifecycle

    func start() {
        lastPercent = power.percent
        lastOnAC = power.onAC
        power.onChange { [weak self] in self?.powerChanged() }

        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshTriggerApps() }
        }
        center.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
            MainActor.assumeIsolated { self?.appTerminated(pid: pid) }
        }
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkExpiry() }
        }

        refreshTriggerApps()
        reconcileClosedLidAfterLaunch()
        apply()
    }

    func prepareForTermination() {
        assertion.release()
        sleepGuard.disarm()
        if UserDefaults.standard.bool(forKey: lidAppliedKey) {
            Privileged.restoreSleepBlocking()
            UserDefaults.standard.set(false, forKey: lidAppliedKey)
        }
    }

    // MARK: Manual sessions

    func start(_ end: End) {
        if case .until(let date) = end, date <= .now { return }
        session = Session(end: end, started: .now)
        scheduleEndTimer()
        apply()
    }

    func start(minutes: Int) {
        start(.until(.now.addingTimeInterval(TimeInterval(minutes * 60))))
    }

    /// The next occurrence of the given clock time (today, or tomorrow if it has passed).
    func start(untilTimeOfDay time: Date) {
        let calendar = Calendar.current
        let parts = calendar.dateComponents([.hour, .minute], from: time)
        guard let next = calendar.nextDate(after: .now, matching: parts, matchingPolicy: .nextTime) else { return }
        start(.until(next))
    }

    func stop() {
        session = nil
        endTimer?.invalidate()
        endTimer = nil
        apply()
    }

    /// Menu toggle: on starts an indefinite session, off ends whatever keeps the Mac awake now.
    func setManual(_ on: Bool) {
        if on { start(.indefinite) } else { stop() }
    }

    // MARK: Settings changes

    func setMode(_ mode: KeepAwakePreferences.Mode) {
        prefs.mode = mode
        apply()
    }

    func setAwakeOnPower(_ value: Bool) {
        prefs.awakeOnPower = value
        apply()
    }

    func setTriggerApps(_ bundleIDs: [String]) {
        prefs.triggerApps = bundleIDs
        refreshTriggerApps()
    }

    func setClosedLid(_ value: Bool) {
        if value && !Privileged.helperInstalled {
            closedLidStatus = .needsHelper
            return
        }
        prefs.closedLid = value
        apply()
    }

    func setCutoff(enabled: Bool, percent: Int) {
        prefs.batteryCutoffEnabled = enabled
        prefs.batteryCutoffPercent = percent
        apply()
    }

    // MARK: Events

    private func powerChanged() {
        let percent = power.percent
        let onAC = power.onAC
        defer {
            lastPercent = percent
            lastOnAC = onAC
        }
        if prefs.batteryCutoffEnabled, !onAC, let percent, session != nil {
            let threshold = prefs.batteryCutoffPercent
            let crossed = (lastPercent.map { $0 > threshold } ?? false) && percent <= threshold
            let unpluggedLow = lastOnAC && percent <= threshold
            if crossed || unpluggedLow {
                stop()
                Notifier.post(id: "keepAwake.cutoff",
                              title: "Keep Awake turned off",
                              body: "Battery is at \(percent)%. Your Mac can sleep normally again.")
                return
            }
        }
        apply()
    }

    private func appTerminated(pid: pid_t?) {
        if case .appQuits(let watched, let name)? = session?.end, watched == pid {
            stop()
            Notifier.post(id: "keepAwake.appQuit", title: "Keep Awake turned off", body: "\(name) quit.")
        }
        refreshTriggerApps()
    }

    private func refreshTriggerApps() {
        let wanted = Set(prefs.triggerApps)
        runningTriggerApps = NSWorkspace.shared.runningApplications
            .filter { app in app.bundleIdentifier.map(wanted.contains) ?? false }
            .compactMap(\.localizedName)
            .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        apply()
    }

    private func scheduleEndTimer() {
        endTimer?.invalidate()
        endTimer = nil
        guard case .until(let date)? = session?.end else { return }
        let timer = Timer(fire: date, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkExpiry() }
        }
        RunLoop.main.add(timer, forMode: .common)
        endTimer = timer
    }

    private func checkExpiry() {
        if case .until(let date)? = session?.end, date <= .now.addingTimeInterval(0.5) {
            stop()
        } else {
            apply()
        }
    }

    // MARK: Applying

    private func apply() {
        if let reason {
            assertion.hold(prefs.mode == .displayAndSystem ? .display : .system,
                           reason: "Wattson: \(describe(reason))")
        } else {
            assertion.release()
        }
        updateIdleWatch(isActive && prefs.mode == .lowEnergy)
        updateClosedLid(wantDisabled: isActive && prefs.closedLid)
    }

    // MARK: Low-energy display

    /// Turns the display off. The Mac keeps running; any key or click wakes the display.
    private func turnDisplayOff() {
        Task { _ = await Shell.run("/usr/bin/pmset", ["displaysleepnow"]) }
    }

    private func updateIdleWatch(_ on: Bool) {
        guard on != (idleTimer != nil) else { return }
        idleTimer?.invalidate()
        idleTimer = nil
        guard on else { return }
        let timer = Timer(timeInterval: 10, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkIdleDisplay() }
        }
        timer.tolerance = 3
        RunLoop.main.add(timer, forMode: .common)
        idleTimer = timer
    }

    private func checkIdleDisplay() {
        let anyInput = CGEventType(rawValue: UInt32.max)!
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        guard idle >= Self.lowEnergyIdleSeconds, CGDisplayIsAsleep(CGMainDisplayID()) == 0 else { return }
        turnDisplayOff()
    }

    private func describe(_ reason: Reason) -> String {
        switch reason {
        case .manual: "Keep Awake is on"
        case .apps(let names): "\(names.joined(separator: ", ")) is open"
        case .power: "connected to power"
        }
    }

    // MARK: Closed-lid mode

    /// Closed-lid mode sets `pmset disablesleep 1` while Keep Awake is on. Without an
    /// external display that is the only way to keep a MacBook running with the lid shut.
    private func updateClosedLid(wantDisabled: Bool) {
        let applied = UserDefaults.standard.bool(forKey: lidAppliedKey)
        guard wantDisabled != applied else {
            if closedLidStatus != .working { closedLidStatus = applied ? .on : .off }
            return
        }
        guard Privileged.helperInstalled else {
            closedLidStatus = wantDisabled ? .needsHelper : .failed("Sleep is still disabled. Install the admin helper or run: sudo pmset -a disablesleep 0")
            return
        }
        lidTask?.cancel()
        closedLidStatus = .working
        lidTask = Task { [lidAppliedKey] in
            do {
                // Arm the guard before disabling sleep, so a crash in between still restores it.
                if wantDisabled { sleepGuard.arm() }
                try await Privileged.pmset(["-a", "disablesleep", wantDisabled ? "1" : "0"], interactive: false)
                if !wantDisabled { sleepGuard.disarm() }
                UserDefaults.standard.set(wantDisabled, forKey: lidAppliedKey)
                closedLidStatus = wantDisabled ? .on : .off
            } catch {
                closedLidStatus = .failed(error.localizedDescription)
            }
            // State may have changed while pmset ran.
            if !Task.isCancelled, (isActive && prefs.closedLid) != wantDisabled {
                updateClosedLid(wantDisabled: isActive && prefs.closedLid)
            }
        }
    }

    /// Matches the saved flag to the real `SleepDisabled` value after launch. If an earlier run
    /// left sleep disabled, `apply()` then turns it back on unless Keep Awake wants it off.
    private func reconcileClosedLidAfterLaunch() {
        Task {
            let disabled = await Privileged.sleepDisabled()
            if !disabled {
                // Restored by the sleep guard or by hand.
                UserDefaults.standard.set(false, forKey: lidAppliedKey)
            } else if UserDefaults.standard.bool(forKey: lidAppliedKey) == false, prefs.closedLid {
                // Disabled by an earlier Wattson run that lost its flag. Treat it as ours.
                UserDefaults.standard.set(true, forKey: lidAppliedKey)
            }
            if UserDefaults.standard.bool(forKey: lidAppliedKey) { sleepGuard.arm() }
            apply()
        }
    }
}
