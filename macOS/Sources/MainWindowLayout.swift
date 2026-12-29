// MainWindowLayout — how the panes of ``MainWindowView`` stand beside and over each
// other. Which of them show at which width is decided in ``WindowPanes``.
import DesignSystem
import SwiftUI
import ViewModels

extension MainWindowView {
    /// Layout tuned from Instruments data — revalidate with a hitch trace before
    /// restructuring. The panes are ZStack siblings sliding via an animated
    /// clipped frame around FIXED-width content (only platform-view origins move
    /// per frame), never structurally inserted (rebuild cost) and never `.offset`
    /// or `.overlay` hosted (both broke AX/XCUITest hit-point resolution). The
    /// detail's padding animates in sync: releasing it in a single instant reflow
    /// produced one 50-80 ms hitch frame per toggle, while the animated reflow
    /// costs ~2-4 ms per frame — affordable since the spectrum view stopped
    /// re-entering window layout (see `InlineSpectrumNSView`).
    var mainSplit: some View {
        let panes = nav.panes(tier)
        return ZStack(alignment: .leading) {
            detailColumn
                .padding(.leading, panes.leading)
                .padding(.trailing, panes.trailing)
            if panes.isSidebarOverContent || panes.isPanelOverContent {
                // A click beside a pane that lies over the list puts it away.
                Color.black.opacity(0.001)
                    .onTapGesture(perform: closeFloatingPanes)
                    .accessibilityHidden(true)
            }
            sidebarPane(panes)
            rightPane(panes)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .animation(.easeOut(duration: 0.15), value: panes.isSidebarOverContent)
        .animation(.easeOut(duration: 0.15), value: panes.isPanelOverContent)
    }

    private func closeFloatingPanes() {
        nav.floatsSidebar = false
        nav.floatsRightPanel = false
    }

    /// The full sidebar and its strip of icons both stay in the window; one of them is
    /// always out of sight. Taking the list out and putting it back would lose where it
    /// was scrolled to and cost a rebuild in the middle of the slide.
    private func sidebarPane(_ panes: WindowPanes) -> some View {
        let isFull = panes.showsFullSidebar
        return ZStack(alignment: .topLeading) {
            fullSidebar
                .frame(width: WindowPanes.sidebarWidth)
                .opacity(isFull ? 1 : 0)
                .allowsHitTesting(isFull && paneTransitionCount == 0)
                .hiddenFromAssistants(while: !isFull)
                .disabled(!isFull)
            SidebarRail(onSearch: searchFromRail, onToggle: toggleSidebar)
                .opacity(isFull ? 0 : 1)
                .allowsHitTesting(!isFull)
                .hiddenFromAssistants(while: isFull)
                .disabled(isFull)
        }
        .frame(width: isFull ? WindowPanes.sidebarWidth : WindowPanes.railWidth, alignment: .leading)
        .neverTallerThanWindow()
        .clipped()
        .paneSurface(edge: .trailing, isOverContent: panes.isSidebarOverContent)
    }

    private var fullSidebar: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer(minLength: 0)
                SidebarButton(icon: "sidebar.leading", help: MacAMPStrings.helpToggleSidebar, action: toggleSidebar)
                    .accessibilityIdentifier("sidebar.toggle")
            }
            .padding(.horizontal, 10)
            .frame(height: SidebarMetrics.titleBarHeight)
            LibrarySearchField(text: $searchText, focusRequest: searchFocusRequest)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            SidebarView(
                folders: environment.libraryFolders.sidebar.nodes,
                onRemoveFolder: { rootId in removeFolder(rootId: rootId) },
                onNewPlaylist: startNewPlaylist
            )
            SidebarFoot(isRail: false)
                .padding(.horizontal, 12)
                .padding(.top, 6)
                .padding(.bottom, 10)
        }
    }

    private func rightPane(_ panes: WindowPanes) -> some View {
        let visible = panes.showsPanel
        return RightPanelView()
            .neverTallerThanWindow()
            .overlay(alignment: .topTrailing) {
                // Over the content it covers the button it was opened with.
                if panes.isPanelOverContent {
                    RightPanelButton().padding(.top, 18).padding(.trailing, ScreenMetrics.inset + 6)
                }
            }
            .paneSurface(edge: .leading, isOverContent: panes.isPanelOverContent)
            .frame(width: visible ? WindowPanes.panelWidth : 0, alignment: .leading)
            .clipped()
            .allowsHitTesting(visible && paneTransitionCount == 0)
            .hiddenFromAssistants(while: !visible)
            .disabled(!visible)
    }

    private var detailColumn: some View {
        VStack(spacing: 0) {
            if !showsOwnHeader { contentHeader }
            contentPane
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { if !showsOwnHeader { UnpaintedScreenShade() } }
        }
        .dropDestination(for: URL.self, action: { urls, _ in
            handleDrop(urls)
        }, isTargeted: { targeted in
            isDropTargeted = targeted
        })
        .overlay { dropOverlay.animation(.easeInOut(duration: 0.15), value: isDropTargeted) }
    }

    private func toggleSidebar() {
        paneTransitionCount += 1
        withAnimation(.easeOut(duration: 0.15)) {
            nav.toggleSidebar(tier)
        } completion: {
            paneTransitionCount -= 1
        }
    }

    private func searchFromRail() {
        toggleSidebar()
        searchFocusRequest += 1
    }

    @ViewBuilder
    private var dropOverlay: some View {
        if isDropTargeted, !showsOwnHeader {
            RoundedRectangle(cornerRadius: tokens.radii.medium)
                .strokeBorder(tokens.hifi.gold.resolve(scheme), lineWidth: 2)
                .overlay(alignment: .bottom) {
                    Text(MacAMPStrings.dropImportHint)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(tokens.hifi.text.resolve(scheme))
                        .padding(.horizontal, 18)
                        .hiFiControl(isActive: true)
                        .padding(.bottom, tokens.spacing.large)
                }
                .allowsHitTesting(false)
                .transition(.opacity)
        }
    }
}

/// A calm ground for the screens that still draw straight on the backdrop. They were
/// made for a picture at a tenth of its strength.
private struct UnpaintedScreenShade: View {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(tokens.hifi.panel.resolve(scheme).opacity(scheme == .dark ? 0.78 : 0.86))
            .padding(.horizontal, ScreenMetrics.inset)
            .padding(.bottom, -12)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Out of reach for VoiceOver and the like while something else is in front.
    ///
    /// `accessibilityHidden(false)` around a pane is not the same as leaving it alone: it
    /// brings back everything that was hidden further in. Adding no trait changes nothing,
    /// and as both are of one type the pane is not built anew when this turns.
    func hiddenFromAssistants(while isHidden: Bool) -> some View {
        isHidden ? accessibilityHidden(true) : accessibilityAddTraits([])
    }
}

private extension View {
    /// A pane with more in it than fits is cut at its lower end. Without this it would
    /// stretch the window's content instead, even while it is out of sight.
    func neverTallerThanWindow() -> some View {
        frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
    }

    /// The see-through ground of a side pane, with a hairline towards the content.
    func paneSurface(edge: Edge, isOverContent: Bool) -> some View {
        modifier(PaneSurface(edge: edge, isOverContent: isOverContent))
    }
}

private struct PaneSurface: ViewModifier {
    let edge: Edge
    let isOverContent: Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .background(tokens.hifi.panel.resolve(scheme).opacity(opacity))
            .overlay(alignment: edge == .leading ? .leading : .trailing) {
                tokens.hifi.veil.resolve(scheme).opacity(0.1).frame(width: 1).allowsHitTesting(false)
            }
            .shadow(color: .black.opacity(isOverContent ? 0.45 : 0), radius: isOverContent ? 18 : 0)
    }

    private var opacity: Double {
        if reduceTransparency { return 1 }
        return isOverContent ? 1 : 0.78
    }
}
