import SwiftUI

// Where the Screen and Battery modules plug into the menu and the Settings window.
// Until a module lands these slots render nothing. To try your section before it is
// integrated, change only the body of your own slot here.

struct ScreenMenuSlot: View {
    var body: some View { ScreenMenuSection(manager: AppModel.shared.screen) }
}

struct BatteryMenuSlot: View {
    var body: some View { BatteryMenuSection(manager: AppModel.shared.battery) }
}

/// Header accessory on the Battery section (e.g. "64 %"). Shown next to the app title.
struct BatteryHeaderSlot: View {
    var body: some View { BatteryHeaderAccessory(manager: AppModel.shared.battery) }
}

struct ScreenSettingsSlot: View {
    var body: some View { EmptyView() }
}

struct BatterySettingsSlot: View {
    var body: some View { BatterySettingsView(manager: AppModel.shared.battery) }
}

enum ModuleAvailability {
    static var batteryMenu: Bool { AppModel.shared.power.hasBattery }
    static let screenSettings = false
    static let batterySettings = true
}
