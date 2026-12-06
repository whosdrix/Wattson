import IOKit.pwr_mgt

/// One IOKit power assertion that can be switched between types or released.
final class PowerAssertion {
    enum Kind: String {
        /// Keeps the display on, which also keeps the system awake.
        case display = "PreventUserIdleDisplaySleep"
        /// Lets the display sleep but keeps the system running.
        case system = "PreventUserIdleSystemSleep"
    }

    private var id = IOPMAssertionID(0)
    private(set) var kind: Kind?

    func hold(_ kind: Kind, reason: String) {
        guard self.kind != kind else { return }
        release()
        let result = IOPMAssertionCreateWithName(kind.rawValue as CFString,
                                                 IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                                 reason as CFString,
                                                 &id)
        if result == kIOReturnSuccess { self.kind = kind }
    }

    func release() {
        guard kind != nil else { return }
        IOPMAssertionRelease(id)
        id = 0
        kind = nil
    }
}
