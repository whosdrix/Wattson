import SwiftUI

/// Built-in Display block of the menu: Extra Dim, Night Shift, True Tone,
/// automatic brightness status, then screen off, lock and screen saver commands.
struct ScreenMenuSection: View {
    @Bindable var manager: ScreenManager

    var body: some View {
        MenuSection("Built-in Display") {
            if manager.hasBuiltInDisplay {
                MenuToggleRow(
                    title: "Extra Dim",
                    subtitle: "Darker than the lowest brightness",
                    isOn: Binding(get: { manager.extraDimOn }, set: { manager.setExtraDim($0) })
                )
                if manager.extraDimOn {
                    ExtraDimSlider(manager: manager)
                        .padding(.horizontal, MenuMetrics.rowInset)
                        .padding(.bottom, 4)
                }
                if manager.nightShiftAvailable {
                    MenuToggleRow(
                        title: "Night Shift",
                        isOn: Binding(get: { manager.nightShiftOn }, set: { manager.setNightShift($0) })
                    )
                }
                if manager.trueToneAvailable {
                    MenuToggleRow(
                        title: "True Tone",
                        isOn: Binding(get: { manager.trueToneOn }, set: { manager.setTrueTone($0) })
                    )
                }
                if manager.autoBrightnessAvailable {
                    MenuRow("Automatic Brightness", action: manager.openDisplaySettings) {
                        Text(manager.autoBrightnessOn ? "On" : "Off")
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .help("Change in System Settings › Displays")
                    .accessibilityHint("Opens Displays settings")
                }

                MenuDivider()

                MenuRow("Turn Screen Off", subtitle: "Mac keeps running until you press a key",
                        systemImage: "display", action: manager.turnScreenOff)
                MenuRow("Lock Screen", systemImage: "lock", action: manager.lockScreen)
                MenuRow("Start Screen Saver", systemImage: "sparkles.tv", action: manager.startScreenSaver)
            } else {
                Text("The built-in display is off.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, MenuMetrics.rowInset)
                    .padding(.vertical, 4)
            }
        }
        .onAppear { manager.refresh() }
    }
}

/// Brightness-style slider for Extra Dim. Right is brighter, like the system brightness slider.
private struct ExtraDimSlider: View {
    @Bindable var manager: ScreenManager

    var body: some View {
        let range = ScreenManager.dimRange
        HStack(spacing: 8) {
            Image(systemName: "sun.min")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Slider(
                value: Binding(get: { 1 - manager.dimAmount }, set: { manager.dimAmount = 1 - $0 }),
                in: (1 - range.upperBound)...(1 - range.lowerBound)
            )
            .controlSize(.small)
            .accessibilityLabel("Extra Dim brightness")
            Image(systemName: "sun.max")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }
}
