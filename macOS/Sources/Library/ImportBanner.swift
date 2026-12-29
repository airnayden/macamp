import DesignSystem
import SwiftUI
import ViewModels

/// Says that music is being added while the Albums screen fills up.
///
/// Reads the import by itself, so that a file more or less redraws this line and not the
/// grid below it.
struct ImportBanner: View {
    let progress: ImportProgressModel

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let state = SidebarImportProgressState(model: progress)
        if state.isVisible {
            ViewThatFits(in: .horizontal) {
                line(state, showsHint: true)
                line(state, showsHint: false)
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .lineLimit(1)
            .padding(.horizontal, 15)
            .frame(maxWidth: .infinity, minHeight: 38)
            .hiFiCard(cornerRadius: 10)
            .padding(.horizontal, ScreenMetrics.inset + 10)
            .padding(.bottom, 12)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("albums.importing")
        }
    }

    private func line(_ state: SidebarImportProgressState, showsHint: Bool) -> some View {
        HStack(spacing: 14) {
            HStack(spacing: 5) {
                Text(state.folderName.map(LibraryGridStrings.adding(from:)) ?? LibraryGridStrings.adding)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                if showsHint { Text(LibraryGridStrings.addingHint).fixedSize() }
            }
            SegmentBar(fraction: state.fraction)
                .frame(minWidth: 90, maxWidth: .infinity)
            if state.total > 0 {
                Text(LibraryGridStrings.added(state.processed, of: state.total))
                    .monospacedDigit()
                    .fixedSize()
            }
        }
    }
}
