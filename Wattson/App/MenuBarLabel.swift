import SwiftUI

/// The menu bar icon. Filled while Keep Awake is on.
/// Design module: replace the symbol names here with the final glyphs.
struct MenuBarLabel: View {
    let isAwake: Bool

    var body: some View {
        Image(systemName: isAwake ? "cup.and.heat.waves.fill" : "cup.and.saucer")
            .accessibilityLabel(isAwake ? "Wattson, keeping Mac awake" : "Wattson")
    }
}
