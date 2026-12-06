import SwiftUI

/// The menu bar icon: an open charge ring around a bolt while idle, a filled disc while
/// Keep Awake runs. Both are template images, so the menu bar tints them for light,
/// dark and wallpaper-tinted bars, and dims them on inactive displays.
struct MenuBarGlyph: View {
    let isAwake: Bool

    var body: some View {
        Image(isAwake ? "MenuBarAwake" : "MenuBarIdle")
            .renderingMode(.template)
            .accessibilityLabel(isAwake ? Text("Wattson, keeping Mac awake") : Text("Wattson"))
    }
}
