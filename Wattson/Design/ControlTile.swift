import SwiftUI

/// A Control Center style round button with a caption under it, for a row of
/// quick toggles or one-shot actions (Night Shift, True Tone, Screen Off).
/// `isOn` nil makes it an action button that never shows a filled state.
struct ControlTile: View {
    let title: LocalizedStringKey
    let systemImage: String
    var isOn: Bool?
    var tint: Color = Design.Tint.active
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button {
            withAnimation(Design.Motion.standard) { action() }
        } label: {
            VStack(spacing: Design.Spacing.small) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                    .symbolVariant(isOn == true ? .fill : .none)
                    .foregroundStyle(isOn == true ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                    .frame(width: 36, height: 36)
                    .background {
                        Circle().fill(isOn == true ? AnyShapeStyle(tint) : AnyShapeStyle(Color.primary.opacity(hovering ? 0.16 : 0.1)))
                    }
                Text(title)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(Text(title))
        .accessibilityValue(isOn.map { $0 ? Text("On") : Text("Off") } ?? Text(""))
        .accessibilityAddTraits(isOn == nil ? .isButton : .isToggle)
    }
}
