import SwiftUI

/// Battery pane of the Settings window.
struct BatterySettingsView: View {
    @Bindable var manager: BatteryManager
    @State private var helperInstalled = Privileged.helperInstalled

    var body: some View {
        @Bindable var prefs = manager.prefs
        Form {
            Section("Notifications") {
                Toggle("When the power adapter is disconnected", isOn: $prefs.notifyUnplugged)
                Toggle("When the battery is low", isOn: $prefs.notifyLow)
                if prefs.notifyLow {
                    percentPicker("Low battery level", selection: $prefs.lowPercent,
                                  choices: BatteryPreferences.lowChoices)
                }
                Toggle("When the battery is charged", isOn: $prefs.notifyFull)
                if prefs.notifyFull {
                    percentPicker("Charged level", selection: $prefs.fullPercent,
                                  choices: BatteryPreferences.fullChoices)
                }
            }

            Section {
                Toggle("Turn on Low Power Mode automatically", isOn: $prefs.autoLowPower)
                if prefs.autoLowPower {
                    percentPicker("When the battery reaches", selection: $prefs.autoLowPowerPercent,
                                  choices: BatteryPreferences.lowChoices)
                    Toggle("Turn off when connected to power", isOn: $prefs.autoLowPowerOffOnPower)
                }
            } header: {
                Text("Low Power Mode")
            } footer: {
                if prefs.autoLowPower && !helperInstalled {
                    Text("Automatic changes need the administrator helper. Install it in General.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else if prefs.autoLowPower && prefs.autoLowPowerOffOnPower {
                    Text("Wattson only turns off Low Power Mode it turned on itself.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { helperInstalled = Privileged.helperInstalled }
    }

    private func percentPicker(_ title: LocalizedStringKey, selection: Binding<Int>, choices: [Int]) -> some View {
        Picker(title, selection: selection) {
            ForEach(choices, id: \.self) { value in
                Text(value, format: .percent.scale(1)).tag(value)
            }
        }
    }
}
