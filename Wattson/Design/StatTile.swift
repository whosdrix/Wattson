import SwiftUI

/// One reading: label on top, large value with its unit below, on a quiet platter.
/// Values use monospaced digits so live updates do not jitter.
struct StatTile: View {
    let label: LocalizedStringKey
    let value: String
    var unit: String?
    var systemImage: String?
    var tint: Color?

    init(_ label: LocalizedStringKey, value: String, unit: String? = nil,
         systemImage: String? = nil, tint: Color? = nil) {
        self.label = label
        self.value = value
        self.unit = unit
        self.systemImage = systemImage
        self.tint = tint
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Spacing.hairline) {
            HStack(spacing: Design.Spacing.xSmall) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.secondary))
                        .accessibilityHidden(true)
                }
                Text(label)
                    .font(Design.Typography.statLabel)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(Design.Typography.statValue)
                    .contentTransition(.numericText())
                if let unit {
                    Text(unit)
                        .font(Design.Typography.statUnit)
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Design.Spacing.medium + 2)
        .padding(.vertical, Design.Spacing.medium)
        .tileBackground()
        .accessibilityElement(children: .combine)
    }
}

/// Two-column grid of `StatTile`s, inset to line up with menu rows.
struct StatTileGrid<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: Design.Spacing.small),
                      GridItem(.flexible(), spacing: Design.Spacing.small)],
            spacing: Design.Spacing.small
        ) {
            content
        }
        .padding(.horizontal, Design.Spacing.rowInset)
        .padding(.vertical, Design.Spacing.xSmall)
    }
}
