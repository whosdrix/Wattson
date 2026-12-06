import SwiftUI

/// Battery block of the menu: charge, live power, health, apps using energy, Low Power Mode.
struct BatteryMenuSection: View {
    @Bindable var manager: BatteryManager

    var body: some View {
        if let snapshot = manager.snapshot {
            MenuSection("Battery") {
                BatteryHeaderAccessory(manager: manager)
            } content: {
                Text(BatteryFormat.status(snapshot))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, MenuMetrics.rowInset)
                    .padding(.bottom, 6)

                BatteryStatsGrid(snapshot: snapshot, health: manager.health)
                    .padding(.horizontal, MenuMetrics.rowInset)
                    .padding(.bottom, 4)

                MenuDivider()
                EnergyAppsList(apps: manager.energyApps)

                MenuDivider()
                MenuToggleRow(
                    title: "Low Power Mode",
                    subtitle: lowPowerSubtitle,
                    isOn: Binding(get: { manager.isLowPowerModeOn },
                                  set: { manager.setLowPowerMode($0) })
                )
                .disabled(manager.isChangingLowPowerMode)

                MenuRow("Battery Settings…", action: openSystemBatterySettings)
            }
            .onAppear { manager.setVisible(true) }
            .onDisappear { manager.setVisible(false) }
        }
    }

    private var lowPowerSubtitle: String? {
        if let error = manager.lowPowerError { return error }
        if manager.prefs.autoLowPower {
            return String(localized: "Turns on at \(manager.prefs.autoLowPowerPercent)%")
        }
        return nil
    }

    private func openSystemBatterySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// Percentage and battery glyph at the right of the section header.
struct BatteryHeaderAccessory: View {
    let manager: BatteryManager

    var body: some View {
        if let s = manager.snapshot {
            HStack(spacing: 5) {
                Text(s.percent, format: .percent.scale(1))
                    .font(.system(size: 13))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                BatteryGlyph(percent: s.percent, isCharging: s.isPluggedIn,
                             isLowPower: manager.isLowPowerModeOn)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Battery \(s.percent) percent"))
            .accessibilityValue(Text(BatteryFormat.status(s)))
        }
    }
}

/// Six readings in two columns: label on the left, value on the right.
private struct BatteryStatsGrid: View {
    let snapshot: BatterySnapshot
    let health: BatteryHealth?

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(spacing: 3) {
                stat("System", systemValue)
                stat("Battery", BatteryFormat.watts(snapshot.batteryWatts, signed: true))
                stat("Charger", chargerValue)
            }
            VStack(spacing: 3) {
                stat("Temperature", BatteryFormat.temperature(snapshot.temperatureCelsius))
                stat("Max capacity", capacityValue)
                stat("Cycle count", "\(snapshot.cycleCount)")
            }
        }
        .font(.system(size: 11))
    }

    private func stat(_ label: LocalizedStringKey, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(label).foregroundStyle(.secondary)
            Spacer(minLength: 4)
            Text(value).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private var systemValue: String {
        snapshot.systemWatts.map { BatteryFormat.watts($0) } ?? "—"
    }

    private var capacityValue: String {
        guard let percent = health?.maximumCapacityPercent ?? snapshot.estimatedMaximumCapacityPercent else { return "—" }
        return percent.formatted(.percent.scale(1))
    }

    private var chargerValue: String {
        guard snapshot.isPluggedIn else { return String(localized: "None") }
        guard let rated = snapshot.chargerRatedWatts else { return "—" }
        return "\(rated) W"
    }
}

/// Apps drawing noticeable power, like the system Battery menu's "Using Significant Energy".
private struct EnergyAppsList: View {
    let apps: [AppEnergyUsage]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(apps.isEmpty ? "No Apps Using Significant Energy" : "Using Significant Energy")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, MenuMetrics.rowInset)
                .padding(.bottom, 2)
            ForEach(apps) { app in
                Button { activate(app) } label: {
                    HStack(spacing: 8) {
                        if let icon = app.icon {
                            Image(nsImage: icon).resizable().frame(width: 16, height: 16)
                        }
                        Text(app.name).lineLimit(1)
                        Spacer(minLength: 8)
                        Text(BatteryFormat.watts(app.watts))
                            .font(.system(size: 11))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(MenuRowButtonStyle())
                .accessibilityLabel(Text("\(app.name), \(BatteryFormat.watts(app.watts))"))
                .accessibilityHint(Text("Switches to the app"))
            }
        }
    }

    private func activate(_ app: AppEnergyUsage) {
        NSRunningApplication(processIdentifier: app.id)?.activate()
    }
}

/// The battery outline from the macOS menu bar, filled to the charge level.
/// Green while on power, yellow in Low Power Mode, red at 10% or lower.
struct BatteryGlyph: View {
    let percent: Int
    let isCharging: Bool
    let isLowPower: Bool

    var body: some View {
        HStack(spacing: 1) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.45), lineWidth: 1)
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(fill)
                    .frame(width: max(2, 19 * CGFloat(min(100, max(0, percent))) / 100))
                    .padding(2)
                if isCharging {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 0.5)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(width: 25, height: 12)
            RoundedRectangle(cornerRadius: 1)
                .fill(Color.primary.opacity(0.45))
                .frame(width: 1.5, height: 4)
        }
        .accessibilityHidden(true)
    }

    private var fill: Color {
        if isLowPower { return .yellow }
        if isCharging { return .green }
        if percent <= 10 { return .red }
        return .primary
    }
}
