# Wattson

A small macOS menu bar app that keeps your MacBook running with the lid closed, on battery,
without an external display. Built for long-running work such as coding agents, builds,
downloads and renders that should not stop when you close the lid.

<img src="docs/menu.png" width="320" alt="Wattson menu: Keep Awake switch with duration, screen and lid closed options, display buttons and battery stats">

## Features

**Keep Awake**
- One switch in the menu bar. Run it until you turn it off, for a set time, or until an app quits.
- **Lid Closed**: the Mac keeps running when you close the lid, even on battery with no display attached.
- **Screen**: keep the display on, let it sleep as usual, or turn it off after 1 minute without input
  to save energy while everything keeps running.
- Optional triggers: stay awake while chosen apps are open or while connected to power.
- Turns itself off at a battery level you choose (10% by default), so the Mac can sleep before it runs flat.

**Display**: Extra Dim (darker than the lowest brightness), Night Shift, True Tone, and Screen Off.

**Battery**: charge, live system and battery power, charger wattage, temperature, maximum capacity,
cycle count, apps using significant energy, and Low Power Mode.

## How closed-lid mode works

macOS power assertions (what `caffeinate` uses) do not stop a MacBook from sleeping when the lid closes
without an external display. Wattson runs `pmset -a disablesleep 1` while Keep Awake is on and
`pmset -a disablesleep 0` when it ends.

Sleep is turned back on when:
- Keep Awake ends (switch off, timer ends, watched app quits, or the battery cutoff is reached),
- Wattson quits,
- Wattson crashes or is force quit: a small watcher process restores sleep within a few seconds.

If anything ever looks stuck, this always restores normal sleep:

```bash
sudo pmset -a disablesleep 0
```

`pmset` needs root. Wattson can install an optional rule at `/etc/sudoers.d/wattson`
(Settings > General > Administrator helper, one password prompt). The rule allows only these exact commands
without a password, because nobody can answer a password prompt with the lid closed:

```
/usr/bin/pmset -a disablesleep 0
/usr/bin/pmset -a disablesleep 1
/usr/bin/pmset -a lowpowermode 0
/usr/bin/pmset -a lowpowermode 1
```

Remove it from the same settings pane or with `sudo rm /etc/sudoers.d/wattson`.

A closed MacBook cools less well. Don't run heavy work with it in a bag or under a pillow.

## Install

Requires macOS 14 or later.

1. Download `Wattson.zip` from [Releases](../../releases) and move `Wattson.app` to Applications.
2. The app is not notarized, so macOS blocks the first launch. Either right-click the app and choose
   **Open**, or run:

   ```bash
   xattr -dr com.apple.quarantine /Applications/Wattson.app
   ```
3. Open Wattson, then Settings > General > Administrator helper > **Install…** to use closed-lid mode.

## Build from source

Needs Xcode 16 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project Wattson.xcodeproj -scheme Wattson -configuration Release -derivedDataPath build build
open build/Build/Products/Release/Wattson.app
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for how the code is organised.

## Privacy

Wattson has no network code, no analytics and no accounts. Night Shift and True Tone use private
macOS frameworks resolved at runtime, so a future macOS version may hide those toggles.

## License

MIT. See [LICENSE](LICENSE).
