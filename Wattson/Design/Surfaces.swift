import SwiftUI

extension View {
    /// The platter behind a stat tile or a grouped block inside the menu window.
    /// The menu window is already glass, so this is a quiet fill, not a second layer of glass,
    /// the same way Control Center draws modules inside its panel.
    func tileBackground(cornerRadius: CGFloat = Design.Radius.tile) -> some View {
        background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.quaternary.opacity(0.6))
        }
    }

    /// A free-standing module outside the menu window (onboarding, a floating HUD).
    /// Liquid Glass on macOS 26, the thick material before that.
    @ViewBuilder
    func moduleBackground(cornerRadius: CGFloat = Design.Radius.module) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26, *) {
            glassEffect(.regular, in: shape)
        } else {
            background(.thickMaterial, in: shape)
        }
    }
}
