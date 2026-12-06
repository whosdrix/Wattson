import SwiftUI

/// The menu bar icon. Filled while Keep Awake is on.
struct MenuBarLabel: View {
    let isAwake: Bool

    var body: some View {
        MenuBarGlyph(isAwake: isAwake)
    }
}
