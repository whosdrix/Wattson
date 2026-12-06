import SwiftUI

/// The window that drops down from the menu bar icon.
/// Order: Keep Awake, Screen, Battery, then app commands.
struct MenuContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            KeepAwakeMenuSection(controller: model.keepAwake)
            MenuDivider()
            ScreenMenuSlot()
            if ModuleAvailability.batteryMenu {
                MenuDivider()
                BatteryMenuSlot()
            }
            MenuDivider()
            MenuRow("Settings…", action: showSettings)
                .keyboardShortcut(",", modifiers: .command)
            MenuRow("Quit Wattson", action: { NSApp.terminate(nil) })
                .keyboardShortcut("q", modifiers: .command)
        }
        .padding(5)
        .frame(width: MenuMetrics.width)
    }

    private func showSettings() {
        NSApp.activate(ignoringOtherApps: true)
        openSettings()
    }
}
