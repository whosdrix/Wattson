import SwiftUI

/// Built-in Display block of the menu: a row of Control Center style buttons
/// (Extra Dim, Night Shift, True Tone, Screen Off), and the Extra Dim slider while it is on.
struct ScreenMenuSection: View {
    @Bindable var manager: ScreenManager

    var body: some View {
        MenuSection("Display") {
            if manager.hasBuiltInDisplay {
                HStack(alignment: .top, spacing: 0) {
                    ControlTile(title: "Extra Dim", systemImage: "sun.min", isOn: manager.extraDimOn) {
                        manager.setExtraDim(!manager.extraDimOn)
                    }
                    if manager.nightShiftAvailable {
                        ControlTile(title: "Night Shift", systemImage: "moon", isOn: manager.nightShiftOn) {
                            manager.setNightShift(!manager.nightShiftOn)
                        }
                    }
                    if manager.trueToneAvailable {
                        ControlTile(title: "True Tone", systemImage: "circle.lefthalf.filled", isOn: manager.trueToneOn) {
                            manager.setTrueTone(!manager.trueToneOn)
                        }
                    }
                    ControlTile(title: "Screen Off", systemImage: "display", action: manager.turnScreenOff)
                        .help("Turns the screen off. The Mac keeps running until you press a key.")
                }
                .padding(.horizontal, 4)
                .padding(.top, 4)
                .padding(.bottom, 2)

                if manager.extraDimOn {
                    ExtraDimSlider(manager: manager)
                        .padding(.horizontal, MenuMetrics.rowInset)
                        .padding(.vertical, 4)
                        .transition(.opacity)
                }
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
