// RightPanelView — the panel on the right of the window: the words of the playing song or
// everything about it, what comes next, and on the album screens the picked album. While a
// suggestion is being looked at, all of it is that suggestion.
import DesignSystem
import SwiftUI

struct RightPanelView: View {
    @Environment(NavigationModel.self) private var nav
    @Environment(\.windowTier) private var tier

    var body: some View {
        if let proposal = nav.pendingProposal {
            ProposalPanel(proposal: proposal)
                .id(proposal.id)
                .frame(width: WindowPanes.panelWidth)
        } else {
            tabbed
        }
    }

    private var tabbed: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                header
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if nav.shownPanelTab != .album, nav.sidebar != .fixed(.queue) {
                    PanelUpNext(count: proxy.size.height > 620 ? 3 : 1)
                }
            }
        }
        .frame(width: WindowPanes.panelWidth)
    }

    private var header: some View {
        HStack(spacing: 8) {
            // Some languages need every point there is.
            ViewThatFits(in: .horizontal) {
                tabs(inset: 13)
                tabs(inset: 10)
                tabs(inset: 7)
            }
            Spacer(minLength: 0)
            // Over the content the panel covers the button it was opened with.
            if tier != .wide { RightPanelButton() }
        }
        .padding(.horizontal, PanelMetrics.inset)
        .padding(.top, 18)
        .padding(.bottom, 10)
        .background { WindowHandle() }
    }

    private func tabs(inset: CGFloat) -> some View {
        HiFiSegments(
            RightPanelStrings.tabs,
            selection: Binding(get: { nav.shownPanelTab }, set: { nav.rightPanelTab = $0 }),
            choices: nav.panelTabs.map { .init($0, $0.label, identifier: "rightPanel.tab.\($0.rawValue)") },
            inset: inset
        )
        .accessibilityIdentifier("rightPanel.tabPicker")
    }

    @ViewBuilder
    private var content: some View {
        switch nav.shownPanelTab {
        case .lyrics: PanelLyrics()
        case .about: SongAboutView()
        case .album:
            if let album = nav.pickedAlbum {
                AlbumPanel(albumId: album).id(album) // each album loads its own songs, once
            }
        }
    }
}

enum PanelMetrics {
    static let inset: CGFloat = 18
}

/// A line that names what stands below it, in the right panel.
struct PanelHeading: View {
    let title: LocalizedStringResource

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    init(_ title: LocalizedStringResource) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundStyle(tokens.hifi.text.resolve(scheme))
            .accessibilityAddTraits(.isHeader)
    }
}

#Preview {
    RightPanelView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .designTokens(.standard)
        .frame(height: 700)
}
