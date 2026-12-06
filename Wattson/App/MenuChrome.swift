import SwiftUI

// Shared building blocks for the menu window, styled after macOS menu bar extras
// (Battery, Wi-Fi, Focus): bold section headers, full-width rows with a hover highlight.
// Design module may restyle these; keep the type names so modules keep compiling.

/// One titled block of the menu. Optional `accessory` sits at the right of the header (a toggle, a value).
struct MenuSection<Content: View, Accessory: View>: View {
    let title: String
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var content: Content

    init(_ title: String, @ViewBuilder accessory: () -> Accessory = { EmptyView() }, @ViewBuilder content: () -> Content) {
        self.title = title
        self.accessory = accessory()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                accessory
            }
            .padding(.horizontal, MenuMetrics.rowInset)
            .padding(.top, 4)
            .padding(.bottom, 2)
            content
        }
    }
}

enum MenuMetrics {
    static let width: CGFloat = 320
    static let rowInset: CGFloat = 10
}

/// A clickable menu row: title, optional subtitle and trailing content, hover highlight.
struct MenuRow<Trailing: View>: View {
    let title: String
    var subtitle: String?
    var systemImage: String?
    var isChecked = false
    @ViewBuilder var trailing: Trailing
    let action: () -> Void

    init(_ title: String, subtitle: String? = nil, systemImage: String? = nil, isChecked: Bool = false,
         action: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.isChecked = isChecked
        self.action = action
        self.trailing = trailing()
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .frame(width: 18)
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                trailing
                if isChecked {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowButtonStyle())
        .accessibilityAddTraits(isChecked ? .isSelected : [])
    }
}

/// Full-width row with the rounded hover highlight macOS uses in menu bar extras.
struct MenuRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        MenuRowBody(configuration: configuration)
    }

    private struct MenuRowBody: View {
        let configuration: Configuration
        @State private var hovering = false
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.system(size: 13))
                .foregroundStyle(isEnabled ? .primary : .tertiary)
                .padding(.horizontal, MenuMetrics.rowInset)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color.primary.opacity(highlight))
                }
                .onHover { hovering = $0 }
        }

        private var highlight: Double {
            guard isEnabled else { return 0 }
            if configuration.isPressed { return 0.16 }
            return hovering ? 0.08 : 0
        }
    }
}

/// A row with a label and a trailing mini switch, like the toggles in Control Center menus.
struct MenuToggleRow: View {
    let title: String
    var subtitle: String?
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
        }
        .font(.system(size: 13))
        .padding(.horizontal, MenuMetrics.rowInset)
        .padding(.vertical, 3)
    }
}

struct MenuDivider: View {
    var body: some View {
        Divider().padding(.horizontal, MenuMetrics.rowInset).padding(.vertical, 5)
    }
}
