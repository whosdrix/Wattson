import SwiftUI
import UniformTypeIdentifiers

struct KeepAwakeSettingsView: View {
    @Bindable var controller: KeepAwakeController
    @State private var selection: String?

    private let cutoffLevels = [5, 10, 15, 20, 25, 30, 40, 50]

    var body: some View {
        Form {
            Section {
                Picker("Display while awake", selection: Binding(
                    get: { controller.prefs.mode },
                    set: { controller.setMode($0) }
                )) {
                    Text("Stays on").tag(KeepAwakePreferences.Mode.displayAndSystem)
                    Text("Sleeps as usual").tag(KeepAwakePreferences.Mode.systemOnly)
                    Text("Turns off after 1 minute without input").tag(KeepAwakePreferences.Mode.lowEnergy)
                }
                .pickerStyle(.radioGroup)
            } footer: {
                Text("The Mac and its apps keep running in every option. A display that is off uses the least energy.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle("Stay awake while connected to power", isOn: Binding(
                    get: { controller.prefs.awakeOnPower },
                    set: { controller.setAwakeOnPower($0) }
                ))
            }

            Section {
                appList
            } header: {
                Text("Stay awake while these apps are open")
            }

            Section {
                Toggle(isOn: Binding(
                    get: { controller.prefs.batteryCutoffEnabled },
                    set: { controller.setCutoff(enabled: $0, percent: controller.prefs.batteryCutoffPercent) }
                )) {
                    Text("Turn off on low battery")
                    Text("Ends Keep Awake and pauses automatic triggers on battery at or below this level.")
                }
                Picker("Battery level", selection: Binding(
                    get: { controller.prefs.batteryCutoffPercent },
                    set: { controller.setCutoff(enabled: controller.prefs.batteryCutoffEnabled, percent: $0) }
                )) {
                    ForEach(cutoffLevels, id: \.self) { Text("\($0)%").tag($0) }
                }
                .disabled(!controller.prefs.batteryCutoffEnabled)
            }

            Section {
                Toggle(isOn: Binding(
                    get: { controller.prefs.closedLid },
                    set: { controller.setClosedLid($0) }
                )) {
                    Text("Closed-lid mode")
                    Text("While Keep Awake is on, sleep is turned off completely, so your Mac keeps running with the lid closed, even on battery without a display. Sleep comes back when Keep Awake ends, when Wattson quits, and within seconds if Wattson crashes. Needs the admin helper in General.")
                }
                .disabled(!Privileged.helperInstalled && !controller.prefs.closedLid)
            } footer: {
                Text("A closed MacBook cools less well. Don't leave it running in a bag.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private var appList: some View {
        if controller.prefs.triggerApps.isEmpty {
            Text("No apps")
                .foregroundStyle(.secondary)
        }
        ForEach(controller.prefs.triggerApps, id: \.self) { bundleID in
            HStack {
                AppIconView(bundleID: bundleID)
                Text(Self.name(for: bundleID))
                Spacer()
                Button {
                    controller.setTriggerApps(controller.prefs.triggerApps.filter { $0 != bundleID })
                } label: {
                    Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Remove \(Self.name(for: bundleID))")
            }
        }
        HStack {
            Spacer()
            Button("Add App…", action: addApp)
        }
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Add"
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return }
        let ids = panel.urls.compactMap { Bundle(url: $0)?.bundleIdentifier }
        var current = controller.prefs.triggerApps
        for id in ids where !current.contains(id) { current.append(id) }
        controller.setTriggerApps(current)
    }

    static func name(for bundleID: String) -> String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return bundleID }
        return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
    }
}

struct AppIconView: View {
    let bundleID: String

    var body: some View {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        Image(nsImage: url.map { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSImage(named: NSImage.applicationIconName)!)
            .resizable()
            .frame(width: 20, height: 20)
            .accessibilityHidden(true)
    }
}
