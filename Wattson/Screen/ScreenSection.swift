import SwiftUI

/// The Built-in Display section of the Wattson menu.
struct ScreenSection: View {
    @ObservedObject var manager: ScreenManager

    init(manager: ScreenManager = .shared) {
        self.manager = manager
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Built-in Display")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            if manager.hasBuiltInDisplay {
                actions
                toggles
            } else {
                Text("The built-in display is off or not present.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear { manager.refresh() }
    }

    private var actions: some View {
        HStack(spacing: 8) {
            ScreenActionButton(title: "Screen Off", symbol: "display", help: "Turn the screen off. The Mac keeps running until you press a key or click.") {
                manager.turnScreenOff()
            }
            ScreenActionButton(title: "Lock", symbol: "lock.fill", help: "Lock the screen now.") {
                manager.lockScreen()
            }
            ScreenActionButton(title: "Screen Saver", symbol: "sparkles.tv", help: "Start the screen saver.") {
                manager.startScreenSaver()
            }
        }
    }

    private var toggles: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScreenToggleRow(
                title: "Extra Dim",
                symbol: "moon.haze",
                isOn: Binding(get: { manager.extraDimOn }, set: manager.setExtraDim)
            )
            if manager.extraDimOn {
                HStack(spacing: 8) {
                    Image(systemName: "sun.min")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Slider(
                        value: Binding(get: { 1 - manager.dimAmount }, set: { manager.dimAmount = 1 - $0 }),
                        in: (1 - ScreenManager.dimRange.upperBound)...(1 - ScreenManager.dimRange.lowerBound)
                    )
                    .controlSize(.small)
                    .accessibilityLabel("Extra Dim brightness")
                    Image(systemName: "sun.max")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .padding(.leading, 30)
            }
            if manager.nightShiftAvailable {
                ScreenToggleRow(
                    title: "Night Shift",
                    symbol: "moon.stars",
                    isOn: Binding(get: { manager.nightShiftOn }, set: manager.setNightShift)
                )
            }
            if manager.trueToneAvailable {
                ScreenToggleRow(
                    title: "True Tone",
                    symbol: "circle.righthalf.filled",
                    isOn: Binding(get: { manager.trueToneOn }, set: manager.setTrueTone)
                )
            }
            if manager.autoBrightnessAvailable {
                Button(action: manager.openAutoBrightnessSettings) {
                    HStack {
                        Label {
                            Text("Automatic Brightness")
                        } icon: {
                            Image(systemName: "sun.max.circle")
                                .foregroundStyle(manager.autoBrightnessOn ? Color.accentColor : .secondary)
                                .frame(width: 22)
                        }
                        Spacer()
                        Text(manager.autoBrightnessOn ? "On" : "Off")
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Change in System Settings > Displays")
                .accessibilityHint("Opens Displays settings")
            }
        }
    }
}

private struct ScreenToggleRow: View {
    let title: String
    let symbol: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol)
                    .foregroundStyle(isOn ? Color.accentColor : .secondary)
                    .frame(width: 22)
            }
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
    }
}

private struct ScreenActionButton: View {
    let title: String
    let symbol: String
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .medium))
                    .frame(height: 18)
                Text(title)
                    .font(.caption)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .help(help)
        .accessibilityHint(help)
    }
}
