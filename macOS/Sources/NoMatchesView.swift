import DesignSystem
import SwiftUI

/// Fills the space under a search or filter field whose term matched nothing. The
/// default message speaks of tracks; other lists pass `nil` and show the title alone.
struct NoMatchesView: View {
    var message: LocalizedStringResource? = MacAMPStrings.filterNoMatchesMessage

    var body: some View {
        StateView(
            systemImage: "magnifyingglass",
            title: MacAMPStrings.filterNoMatchesTitle,
            message: message
        )
        .accessibilityIdentifier("library.filter.noMatches")
        .synthwaveEmptyBackground()
    }
}

#Preview {
    NoMatchesView()
        .designTokens(.standard)
        .frame(width: 640, height: 400)
}
