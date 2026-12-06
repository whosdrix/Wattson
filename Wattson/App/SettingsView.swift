import SwiftUI

/// Settings window, laid out like a standard macOS settings pane (toolbar tabs, grouped forms).
struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TabView {
            GeneralSettingsView(loginItem: model.loginItem)
                .tabItem { Label("General", systemImage: "gearshape") }
            KeepAwakeSettingsView(controller: model.keepAwake)
                .tabItem { Label("Keep Awake", systemImage: "cup.and.heat.waves") }
            if ModuleAvailability.screenSettings {
                ScreenSettingsSlot()
                    .tabItem { Label("Display", systemImage: "sun.max") }
            }
            if ModuleAvailability.batterySettings {
                BatterySettingsSlot()
                    .tabItem { Label("Battery", systemImage: "battery.75percent") }
            }
        }
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct GeneralSettingsView: View {
    @Bindable var loginItem: LoginItem
    @State private var helperInstalled = Privileged.helperInstalled
    @State private var helperError: String?

    var body: some View {
        Form {
            Section {
                Toggle("Open Wattson at login", isOn: Binding(
                    get: { loginItem.isEnabled },
                    set: { loginItem.setEnabled($0) }
                ))
                if loginItem.needsApproval {
                    LabeledContent("Allow Wattson in Login Items to finish turning this on.") {
                        Button("Open Login Items") { loginItem.openSystemSettings() }
                    }
                    .font(.callout)
                }
                if let error = loginItem.lastError {
                    Text(error).font(.callout).foregroundStyle(.red)
                }
            }

            Section {
                LabeledContent {
                    if helperInstalled {
                        Button("Remove") { change { try Privileged.removeHelper() } }
                    } else {
                        Button("Install…") { change { try Privileged.installHelper() } }
                    }
                } label: {
                    Text("Administrator helper")
                    Text(helperInstalled
                         ? "Installed. Wattson can change sleep and Low Power Mode without asking each time."
                         : "Lets Wattson change sleep and Low Power Mode without a password prompt each time. Closed-lid mode needs it.")
                }
                if let helperError {
                    Text(helperError).font(.callout).foregroundStyle(.red)
                }
            } footer: {
                Text("Adds a rule to \(Privileged.rulePath) that allows only the commands `pmset -a disablesleep 0/1` and `pmset -a lowpowermode 0/1`.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            loginItem.refresh()
            helperInstalled = Privileged.helperInstalled
        }
    }

    private func change(_ action: () throws -> Void) {
        do {
            try action()
            helperError = nil
        } catch Privileged.Failure.cancelled {
            helperError = nil
        } catch {
            helperError = error.localizedDescription
        }
        helperInstalled = Privileged.helperInstalled
    }
}
