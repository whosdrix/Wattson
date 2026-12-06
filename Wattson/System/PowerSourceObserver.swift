import Foundation
import IOKit.ps

/// Minimal power-source state (charge level and AC) shared by every module.
/// Updates whenever macOS reports a power-source change.
@Observable
final class PowerSourceObserver {
    private(set) var percent: Int?
    private(set) var onAC = true
    private(set) var hasBattery = false

    @ObservationIgnored private var listeners: [() -> Void] = []
    @ObservationIgnored private var source: CFRunLoopSource?

    init() {
        refresh()
        let context = Unmanaged.passUnretained(self).toOpaque()
        source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let observer = Unmanaged<PowerSourceObserver>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { observer.refresh() }
        }, context)?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode) }
    }

    /// Called after every refresh, on the main actor.
    func onChange(_ listener: @escaping () -> Void) {
        listeners.append(listener)
    }

    func refresh() {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let providing = IOPSGetProvidingPowerSourceType(info).takeUnretainedValue() as String
        onAC = providing == kIOPMACPowerKey
        let list = IOPSCopyPowerSourcesList(info).takeRetainedValue() as [CFTypeRef]
        var found: Int?
        for item in list {
            guard let description = IOPSGetPowerSourceDescription(info, item)?.takeUnretainedValue() as? [String: Any],
                  (description[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType,
                  let current = description[kIOPSCurrentCapacityKey] as? Int,
                  let max = description[kIOPSMaxCapacityKey] as? Int, max > 0
            else { continue }
            found = Int((Double(current) / Double(max) * 100).rounded())
        }
        percent = found
        hasBattery = found != nil
        listeners.forEach { $0() }
    }
}
