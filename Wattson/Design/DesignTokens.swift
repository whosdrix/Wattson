import SwiftUI

/// Wattson's shared look. Values follow the macOS 26 menu bar extras (Battery, Wi-Fi, Focus)
/// and Control Center, so the menu reads as part of the system rather than a custom skin.
enum Design {
    /// 4 pt grid. Use these instead of literal paddings.
    enum Spacing {
        static let hairline: CGFloat = 2
        static let xSmall: CGFloat = 4
        static let small: CGFloat = 6
        static let medium: CGFloat = 8
        static let large: CGFloat = 12
        static let xLarge: CGFloat = 16

        /// Horizontal inset of rows inside the menu window. Matches `MenuMetrics.rowInset`.
        static let rowInset: CGFloat = 10
        /// Vertical padding of a single-line menu row.
        static let rowVertical: CGFloat = 4
        /// Gap between the label column and the trailing control of a row.
        static let rowGap: CGFloat = 8
    }

    enum Radius {
        /// Hover highlight of a menu row.
        static let row: CGFloat = 5
        /// Stat tiles and grouped platters inside the menu.
        static let tile: CGFloat = 10
        /// Larger modules, Control Center style.
        static let module: CGFloat = 14
    }

    enum Size {
        /// Menu window width. Matches `MenuMetrics.width`.
        static let menuWidth: CGFloat = 320
        /// Round glyph of a Control Center toggle.
        static let controlGlyph: CGFloat = 26
        /// Leading SF Symbol column of a plain menu row.
        static let rowIcon: CGFloat = 18
        /// Menu bar glyph canvas, in points.
        static let menuBarGlyph: CGFloat = 18
    }

    /// Text styles of the menu. Fixed sizes, like the system's own menus,
    /// which do not follow Dynamic Type on macOS.
    enum Typography {
        static let sectionTitle = Font.system(size: 13, weight: .semibold)
        static let groupTitle = Font.system(size: 11, weight: .semibold)
        static let row = Font.system(size: 13)
        static let rowSubtitle = Font.system(size: 11)
        static let statValue = Font.system(size: 17, weight: .semibold).monospacedDigit()
        static let statUnit = Font.system(size: 11, weight: .medium)
        static let statLabel = Font.system(size: 11)
    }

    /// Semantic tints. Each maps to a system color so light, dark and
    /// Increase Contrast come for free. Use one per meaning, never for decoration.
    enum Tint {
        /// A toggle or control that is on.
        static let active = Color.accentColor
        /// Keep Awake running.
        static let awake = Color.orange
        /// Charging, healthy battery.
        static let charging = Color.green
        /// Low Power Mode, the system's own yellow.
        static let lowPower = Color.yellow
        /// Low battery or a failed action.
        static let critical = Color.red
    }

    enum Motion {
        /// State changes in the menu: expand, collapse, toggle fill.
        static let standard = Animation.snappy(duration: 0.22)
    }
}
