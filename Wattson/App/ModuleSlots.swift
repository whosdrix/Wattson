import SwiftUI

// Where the Screen and Battery modules plug into the menu and the Settings window.
// Until a module lands these slots render nothing. To try your section before it is
// integrated, change only the body of your own slot here.

struct ScreenMenuSlot: View {
    var body: some View { ScreenMenuSection(manager: AppModel.shared.screen) }
}

struct BatteryMenuSlot: View {
    var body: some View { EmptyView() }
}

/// Header accessory on the Battery section (e.g. "64 %"). Shown next to the app title.
struct BatteryHeaderSlot: View {
    var body: some View { EmptyView() }
}

struct ScreenSettingsSlot: View {
    var body: some View { EmptyView() }
}

struct BatterySettingsSlot: View {
    var body: some View { EmptyView() }
}

enum ModuleAvailability {
    static let batteryMenu = false
    static let screenSettings = false
    static let batterySettings = false
}
