import SwiftUI

/// Keep Awake block of the menu: master switch, status line, durations, closed-lid switch.
struct KeepAwakeMenuSection: View {
    @Bindable var controller: KeepAwakeController
    @State private var expanded: Expansion?
    @AppStorage("menu.keepAwakeDurationsShown") private var showDurations = false
    @State private var untilTime = Calendar.current.date(byAdding: .hour, value: 2, to: .now) ?? .now
    @State private var customHours = 1
    @State private var customMinutes = 30

    private enum Expansion { case time, custom }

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

            MenuRow("Turn On For", subtitle: nil, action: {
                withAnimation(.snappy(duration: 0.2)) { showDurations.toggle() }
            }) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(showDurations ? 90 : 0))
            }
            if showDurations {
                VStack(alignment: .leading, spacing: 0) {
                    durationRow("For 15 Minutes", minutes: 15)
                    durationRow("For 1 Hour", minutes: 60)
                    durationRow("For 3 Hours", minutes: 180)

                    MenuRow("Until a Time…", isChecked: isUntilTime && expanded == nil, action: { toggle(.time) })
                    if expanded == .time {
                        inlinePanel {
                            DatePicker("Time", selection: $untilTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                                .datePickerStyle(.field)
                            Spacer()
                            Button("Start") {
                                controller.start(untilTimeOfDay: untilTime)
                                expanded = nil
                            }
                            .keyboardShortcut(.defaultAction)
                        }
                    }

                    MenuRow("Custom Duration…", action: { toggle(.custom) })
                    if expanded == .custom {
                        inlinePanel {
                            Stepper("\(customHours) h", value: $customHours, in: 0...23)
                                .fixedSize()
                            Stepper("\(customMinutes) min", value: $customMinutes, in: 0...55, step: 5)
                                .fixedSize()
                            Spacer()
                            Button("Start") {
                                let total = customHours * 60 + customMinutes
                                guard total > 0 else { return }
                                controller.prefs.customMinutes = total
                                controller.start(minutes: total)
                                expanded = nil
                            }
                            .keyboardShortcut(.defaultAction)
                            .disabled(customHours * 60 + customMinutes == 0)
                        }
                    }

                    AppQuitMenu(controller: controller)

                }
                .padding(.leading, 12)
            }

            DisplayModeMenu(controller: controller)
            MenuToggleRow(title: "Closed-Lid Mode", subtitle: closedLidSubtitle, isOn: Binding(
                get: { controller.prefs.closedLid },
                set: { controller.setClosedLid($0) }
            ))
        }
        .onAppear {
            let saved = max(controller.prefs.customMinutes, 5)
            customHours = saved / 60
            customMinutes = (saved % 60) / 5 * 5
        }
    }

    private var isUntilTime: Bool {
        guard case .until? = controller.session?.end else { return false }
        return !isPreset
    }

    private var isPreset: Bool {
        guard let session = controller.session, case .until(let end) = session.end else { return false }
        let minutes = Int((end.timeIntervalSince(session.started) / 60).rounded())
        return [15, 60, 180].contains(minutes)
    }

    private func durationRow(_ title: String, minutes: Int) -> some View {
        MenuRow(title, isChecked: isCurrentPreset(minutes), action: {
            expanded = nil
            controller.start(minutes: minutes)
        })
    }

    private func isCurrentPreset(_ minutes: Int) -> Bool {
        guard let session = controller.session, case .until(let end) = session.end else { return false }
        return Int((end.timeIntervalSince(session.started) / 60).rounded()) == minutes
    }

    private func toggle(_ expansion: Expansion) {
        withAnimation(.snappy(duration: 0.2)) {
            expanded = expanded == expansion ? nil : expansion
        }
    }

    private func inlinePanel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 8) { content() }
            .controlSize(.small)
            .padding(.horizontal, MenuMetrics.rowInset)
            .padding(.vertical, 6)
            .transition(.opacity)
    }

    private var closedLidSubtitle: String? {
        switch controller.closedLidStatus {
        case .off: controller.prefs.closedLid ? "Keeps running with the lid closed while on" : nil
        case .on: "Safe to close the lid"
        case .working: "Applying…"
        case .needsHelper: "Install the admin helper in Settings first"
        case .failed(let message): message
        }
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
                Text("Display")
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
        .accessibilityLabel("Display while awake")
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

/// "Until an App Quits" row with a submenu of open apps.
struct AppQuitMenu: View {
    let controller: KeepAwakeController
    @State private var apps = Self.openApps()

    private static func openApps() -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.processIdentifier != getpid() }
            .sorted { ($0.localizedName ?? "").localizedStandardCompare($1.localizedName ?? "") == .orderedAscending }
    }

    var body: some View {
        Menu {
            ForEach(apps, id: \.processIdentifier) { app in
                Button {
                    controller.start(.appQuits(pid: app.processIdentifier, name: app.localizedName ?? "App"))
                } label: {
                    if let icon = app.icon {
                        Image(nsImage: Self.menuIcon(icon))
                    }
                    Text(app.localizedName ?? "App")
                }
            }
        } label: {
            HStack {
                Text("Until an App Quits")
                Spacer()
                if case .appQuits(_, let name)? = controller.session?.end {
                    Text(name).foregroundStyle(.secondary)
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .semibold))
                }
            }
        }
        .menuStyle(.button)
        .buttonStyle(MenuRowButtonStyle())
        .menuIndicator(.hidden)
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) { _ in apps = Self.openApps() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { _ in apps = Self.openApps() }
    }

    private static func menuIcon(_ icon: NSImage) -> NSImage {
        let copy = icon.copy() as! NSImage
        copy.size = NSSize(width: 16, height: 16)
        return copy
    }
}
