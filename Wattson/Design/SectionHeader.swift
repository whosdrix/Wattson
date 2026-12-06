import SwiftUI

/// Header of a menu block. `.section` is the bold title that opens a module
/// ("Battery" in the Battery menu); `.group` is the small secondary heading
/// inside a module ("Using Significant Energy").
struct SectionHeader<Accessory: View>: View {
    enum Level { case section, group }

    let title: LocalizedStringKey
    var level: Level = .section
    @ViewBuilder var accessory: Accessory

    init(_ title: LocalizedStringKey, level: Level = .section,
         @ViewBuilder accessory: () -> Accessory) {
        self.title = title
        self.level = level
        self.accessory = accessory()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Design.Spacing.rowGap) {
            Text(title)
                .font(level == .section ? Design.Typography.sectionTitle : Design.Typography.groupTitle)
                .foregroundStyle(level == .section ? .primary : .secondary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Design.Spacing.rowGap)
            accessory
                .font(Design.Typography.row)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, Design.Spacing.rowInset)
        .padding(.top, level == .section ? Design.Spacing.xSmall : Design.Spacing.medium)
        .padding(.bottom, Design.Spacing.hairline)
    }
}

extension SectionHeader where Accessory == EmptyView {
    init(_ title: LocalizedStringKey, level: Level = .section) {
        self.init(title, level: level) { EmptyView() }
    }
}
