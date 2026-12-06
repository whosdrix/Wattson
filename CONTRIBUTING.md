# Wattson: how modules plug in

Native macOS menu bar app. SwiftUI, `MenuBarExtra` with `.window` style, `LSUIElement` (no Dock icon).
Project file is generated: edit `project.yml`, then run `xcodegen generate`. Do not hand-edit `Wattson.xcodeproj`.

Build and run:

    xcodegen generate && xcodebuild -project Wattson.xcodeproj -scheme Wattson -derivedDataPath build build
    open build/Build/Products/Debug/Wattson.app

Swift 6, default actor isolation is `MainActor`. Mark background work `nonisolated` or use `Task.detached`.

## Folders and owners

| Folder | Owns |
| --- | --- |
| `Wattson/App/` | App entry, `AppModel`, menu layout, Settings window, launch at login, shared menu building blocks |
| `Wattson/KeepAwake/` | Keep Awake engine and its menu section and settings pane |
| `Wattson/System/` | Shared helpers: `Shell`, `Privileged` (root `pmset`), `Notifier`, `PowerSourceObserver`, private API shim |
| `Wattson/Screen/` | Built-in screen module |
| `Wattson/Battery/` | Battery module |
| `Wattson/Design/` | App icon, menu bar glyphs, styling |

Edit only your own folder. Commit only your own paths (`git add Wattson/Battery`), never `git add -A`.
Several threads share this checkout.

## Module contract

Each module provides:

1. A manager: `@Observable final class XManager` (no `ObservableObject` needed). Init takes what it needs,
   e.g. `init(power: PowerSourceObserver)`. Start timers and observers in `func start()`, not in `init`.
2. A menu section view: `struct XMenuSection: View`, built from the blocks in `App/MenuChrome.swift`:
   `MenuSection("Title") { … }`, `MenuRow`, `MenuToggleRow`, `MenuDivider`. Width is `MenuMetrics.width` (320 pt).
   Keep the menu short; put options in the settings pane.
3. Optional settings pane: `struct XSettingsView: View`, a `Form` with `.formStyle(.grouped)`.

The App owner wires them into `AppModel`, `App/ModuleSlots.swift` (menu and settings slots) and
`App/SettingsView.swift`. To try your section before it is wired in, edit only your own slot's body in
`ModuleSlots.swift` and say so when you hand over.

Menu order: Keep Awake, Screen, Battery, then Settings and Quit.

## Shared helpers

- `PowerSourceObserver` (`AppModel.shared.power`): `percent`, `onAC`, `hasBattery`, `onChange { }`. Use it instead of a second IOPS listener.
- `Privileged.pmset(["-a", "lowpowermode", "1"])`: runs as root. Uses the optional sudoers helper
  (no prompt) when installed, otherwise the macOS admin prompt. The helper only allows
  `pmset -a disablesleep 0|1` and `pmset -a lowpowermode 0|1`. Need another command? Ask the App owner to add it to `Privileged.allowedCommands`.
- `Shell.run(path, args)`: async process runner.
- `Notifier.post(id:title:body:)`: local notification.
- `System/PrivateDisplay.h`: runtime-resolved private APIs, safe if a symbol is missing:
  Night Shift and True Tone get/set (CoreBrightness), auto-brightness read only (`WSAutoBrightnessState`),
  `WSLockScreen()`, `WSResponsiblePid(pid)` (groups helper processes under their app for energy lists).
  Tested on macOS 26.6: setting auto-brightness through CoreBrightness or CoreDisplay does not take effect
  from an unentitled app, so link to Displays settings instead.

## Look and feel

Match macOS menu bar extras (Battery, Wi-Fi, Focus) and System Settings: system font, SF Symbols,
semantic colors, sentence-style labels, title case for menu commands, no custom chrome.
