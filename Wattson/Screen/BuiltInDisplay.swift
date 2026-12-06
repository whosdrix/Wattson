import AppKit
import CoreGraphics

/// Finds the Mac's built-in panel and reads or changes settings that only apply to it.
enum BuiltInDisplay {
    /// The built-in panel's display ID, or nil on a desktop Mac or with the lid closed.
    static var displayID: CGDirectDisplayID? {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else { return nil }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &ids, &count) == .success else { return nil }
        return ids.first { CGDisplayIsBuiltin($0) != 0 && CGDisplayIsActive($0) != 0 }
    }

    /// The NSScreen showing the built-in panel.
    static var screen: NSScreen? {
        guard let id = displayID else { return nil }
        return NSScreen.screens.first { $0.displayID == id }
    }

    // MARK: Automatic brightness
    //
    // CoreBrightness accepts a write to "DisplayBrightnessAuto" from a normal app but
    // ignores it (tested on macOS 26), so Wattson only reads the state and links to
    // System Settings to change it.

    /// Whether this Mac reports an automatic brightness setting (needs an ambient light sensor).
    static var autoBrightnessAvailable: Bool { WSAutoBrightnessState() >= 0 }

    static var autoBrightnessEnabled: Bool { WSAutoBrightnessState() == 1 }

    static func openDisplaySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Displays-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}
