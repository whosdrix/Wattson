import SwiftUI

/// A Control Center style toggle: round glyph that fills with the tint when on,
/// title and status line beside it. The whole row is the hit target, like Wi-Fi or
/// Focus in Control Center. Use it for a module's main switch; use `MenuToggleRow`
/// for secondary options.
struct ControlToggleRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    var status: LocalizedStringKey?
    var tint: Color = Design.Tint.active
    @Binding var isOn: Bool

    init(_ title: LocalizedStringKey, systemImage: String, status: LocalizedStringKey? = nil,
         tint: Color = Design.Tint.active, isOn: Binding<Bool>) {
        self.title = title
        self.systemImage = systemImage
        self.status = status
        self.tint = tint
        self._isOn = isOn
    }

    var body: some View {
        Button {
            withAnimation(Design.Motion.standard) { isOn.toggle() }
        } label: {
            HStack(spacing: Design.Spacing.medium + 2) {
                ControlGlyph(systemImage: systemImage, isOn: isOn, tint: tint)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(Design.Typography.row.weight(.medium))
                    if let status {
                        Text(status)
                            .font(Design.Typography.rowSubtitle)
                            .foregroundStyle(.secondary)
                            .contentTransition(.opacity)
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(ControlRowButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(isOn ? Text("On") : Text("Off"))
        .accessibilityHint(status.map { Text($0) } ?? Text(""))
        .accessibilityAddTraits(.isToggle)
    }
}

/// The round glyph on its own, for places that need it without the row.
struct ControlGlyph: View {
    let systemImage: String
    let isOn: Bool
    var tint: Color = Design.Tint.active

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 12, weight: .semibold))
            .symbolVariant(isOn ? .fill : .none)
            .foregroundStyle(isOn ? AnyShapeStyle(onTint) : AnyShapeStyle(.primary))
            .frame(width: Design.Size.controlGlyph, height: Design.Size.controlGlyph)
            .background {
                Circle().fill(isOn ? AnyShapeStyle(tint) : AnyShapeStyle(.quaternary))
            }
            .accessibilityHidden(true)
    }

    /// White on saturated tints; black on yellow, where white falls below 3:1.
    private var onTint: Color {
        tint == Design.Tint.lowPower ? .black : .white
    }
}

/// Row highlight shared by Control Center style rows: same rounded hover as `MenuRowButtonStyle`.
private struct ControlRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        RowBody(configuration: configuration)
    }

    private struct RowBody: View {
        let configuration: Configuration
        @State private var hovering = false
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .opacity(isEnabled ? 1 : 0.45)
                .padding(.horizontal, Design.Spacing.rowInset - 4)
                .padding(.vertical, Design.Spacing.xSmall)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    RoundedRectangle(cornerRadius: Design.Radius.row + 3, style: .continuous)
                        .fill(Color.primary.opacity(highlight))
                }
                .padding(.horizontal, 4)
                .onHover { hovering = $0 }
        }

        private var highlight: Double {
            guard isEnabled else { return 0 }
            if configuration.isPressed { return 0.16 }
            return hovering ? 0.08 : 0
        }
    }
}
