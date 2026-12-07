import SwiftUI

/// Keep Awake block of the menu: main switch, how long, what the display does, closed lid.
struct KeepAwakeMenuSection: View {
    @Bindable var controller: KeepAwakeController

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                ControlToggleRow("Keep Awake",
                                 systemImage: "cup.and.heat.waves",
                                 status: LocalizedStringKey(KeepAwakeStatusLine.text(for: controller, now: context.date)),
                                 tint: Design.Tint.awake,
                                 isOn: Binding(
                                    get: { controller.isActive },
                                    set: { controller.setManual($0) }
                                 ))
            }
            .padding(.bottom, 2)

            DurationMenu(controller: controller)
            DisplayModeMenu(controller: controller)
            MenuToggleRow(title: "Lid Closed", subtitle: closedLidSubtitle, isOn: Binding(
                get: { controller.prefs.closedLid },
                set: { controller.setClosedLid($0) }
            ))
        }
    }

    private var closedLidSubtitle: String? {
        switch controller.closedLidStatus {
        case .off: controller.prefs.closedLid ? "Keeps running with the lid closed" : "Sleeps when the lid closes"
        case .on: "Safe to close the lid"
        case .working: "Applying…"
        case .needsHelper: "Install the helper in Settings first"
        case .failed(let message): message
        }
    }
}

/// "Turn On For" row with a pop-up of durations and running apps.
struct DurationMenu: View {
    let controller: KeepAwakeController
    @State private var apps: [NSRunningApplication] = []

    private static let presets: [(String, Int)] = [
        ("15 Minutes", 15), ("30 Minutes", 30), ("1 Hour", 60),
        ("2 Hours", 120), ("4 Hours", 240), ("8 Hours", 480),
    ]

    var body: some View {
        Menu {
            Button { controller.start(.indefinite) } label: {
                checked("Until Turned Off", controller.session?.end == .indefinite)
            }
            Divider()
            ForEach(Self.presets, id: \.1) { title, minutes in
                Button { controller.start(minutes: minutes) } label: {
                    checked(title, currentMinutes == minutes)
                }
            }
            Divider()
            Menu("Until an App Quits") {
                ForEach(apps, id: \.processIdentifier) { app in
                    Button {
                        controller.start(.appQuits(pid: app.processIdentifier, name: app.localizedName ?? "App"))
                    } label: {
                        if let icon = app.icon { Image(nsImage: Self.menuIcon(icon)) }
                        Text(app.localizedName ?? "App")
                    }
                }
            }
        } label: {
            HStack {
                Text("Turn On For")
                Spacer()
                Text(currentLabel).foregroundStyle(.secondary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .menuStyle(.button)
        .buttonStyle(MenuRowButtonStyle())
        .menuIndicator(.hidden)
        .onAppear { apps = Self.openApps() }
        .accessibilityLabel("Turn Keep Awake on for")
    }

    private var currentMinutes: Int? {
        guard let session = controller.session, case .until(let end) = session.end else { return nil }
        return Int((end.timeIntervalSince(session.started) / 60).rounded())
    }

    private var currentLabel: String {
        switch controller.session?.end {
        case .indefinite?: "Until Turned Off"
        case .appQuits(_, let name)?: name
        case .until?: Self.presets.first { $0.1 == currentMinutes }?.0 ?? "Custom"
        case nil: "Choose"
        }
    }

    @ViewBuilder
    private func checked(_ title: String, _ on: Bool) -> some View {
        if on { Label(title, systemImage: "checkmark") } else { Text(title) }
    }

    private static func openApps() -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.processIdentifier != getpid() }
            .sorted { ($0.localizedName ?? "").localizedStandardCompare($1.localizedName ?? "") == .orderedAscending }
    }

    private static func menuIcon(_ icon: NSImage) -> NSImage {
        let copy = icon.copy() as! NSImage
        copy.size = NSSize(width: 16, height: 16)
        return copy
    }
}

/// One line describing why and until when the Mac stays awake.
struct KeepAwakeStatusLine: View {
    let controller: KeepAwakeController

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(Self.text(for: controller, now: context.date))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(2)
        }
    }

    static func text(for controller: KeepAwakeController, now: Date) -> String {
        guard let reason = controller.reason else {
            if controller.autoSuppressed { return "Paused: battery at or below \(controller.prefs.batteryCutoffPercent)%" }
            return "Off"
        }
        switch reason {
        case .manual(let session):
            switch session.end {
            case .indefinite:
                return "On until you turn it off"
            case .until(let date):
                let left = max(0, date.timeIntervalSince(now))
                return "Until \(date.formatted(date: .omitted, time: .shortened)), \(Self.remaining(left)) left"
            case .appQuits(_, let name):
                return "On until \(name) quits"
            }
        case .apps(let names):
            return "On while \(ListFormatter.localizedString(byJoining: names)) \(names.count == 1 ? "is" : "are") open"
        case .power:
            return "On while connected to power"
        }
    }

    static func remaining(_ seconds: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = seconds >= 3600 ? [.hour, .minute] : [.minute, .second]
        return formatter.string(from: seconds) ?? ""
    }
}

/// "Display" row with a pop-up of what the display does while the Mac is kept awake.
struct DisplayModeMenu: View {
    let controller: KeepAwakeController

    var body: some View {
        Menu {
            Picker("While Awake", selection: Binding(
                get: { controller.prefs.mode },
                set: { controller.setMode($0) }
            )) {
                ForEach(KeepAwakePreferences.Mode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.inline)
        } label: {
            HStack {
                Text("Screen")
                Spacer()
                Text(Self.shortTitle(controller.prefs.mode)).foregroundStyle(.secondary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .menuStyle(.button)
        .buttonStyle(MenuRowButtonStyle())
        .menuIndicator(.hidden)
        .accessibilityLabel("Screen while awake")
        .accessibilityValue(controller.prefs.mode.title)
    }

    static func shortTitle(_ mode: KeepAwakePreferences.Mode) -> String {
        switch mode {
        case .displayAndSystem: "Stays On"
        case .systemOnly: "Sleeps as Usual"
        case .lowEnergy: "Off After 1 Min"
        }
    }
}
