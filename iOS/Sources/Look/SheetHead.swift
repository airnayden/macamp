import DesignSystem
import SwiftUI

/// The top of a sheet: the arrow that closes it, its name, and what else belongs there.
struct SheetHead<Extras: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder let extras: Extras

    @Environment(\.dismiss) private var dismiss
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 6) {
            Button { dismiss() } label: { Image(systemName: "chevron.down") }
                .buttonStyle(GoldIconStyle())
                .accessibilityLabel(Text(NowPlayingStrings.close))
                .accessibilityIdentifier("sheet.close")
            Text(title)
                .headingWords(24)
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            extras
        }
        .padding(.horizontal, 8)
        .frame(minHeight: 56)
        .padding(.top, 10)
    }
}
