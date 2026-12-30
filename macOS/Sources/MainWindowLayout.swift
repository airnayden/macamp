// MainWindowLayout — how the panes of ``MainWindowView`` stand beside and over each
// other. Which of them show at which width is decided in ``WindowPanes``.
import DesignSystem
import SwiftUI
import ViewModels

extension MainWindowView {
    @ViewBuilder
    var screens: some View {
        if nav.showsWelcome {
            takingFiles(WelcomeScreen()).transition(.opacity)
        } else {
            mainSplit
        }
    }

    /// How it stays smooth is written down in ``PaneSplit``. The panes are always in the
    /// window, sliding behind a clipped frame around content of a FIXED width: putting them
    /// in and taking them out would cost a rebuild in the middle of the slide, and an
    /// `.offset` or `.overlay` breaks where VoiceOver and the UI tests find things.
    var mainSplit: some View {
        PaneSplit(
            panes: nav.panes(tier),
            screenPanes: nav.panes(tier, behindDetour: true),
            hasFront: nav.detour != nil,
            onTapBeside: closeFloatingPanes,
            screen: takingFiles(
                chosenScreen
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .tellsWhenBrowsed(settings.dimsWhileBrowsing && nav.detour == nil)
            ),
            front: front,
            sidebar: sidebarPane,
            panel: rightPane
        )
    }

    private func closeFloatingPanes() {
        nav.floatsSidebar = false
        nav.floatsRightPanel = false
    }

    /// The full sidebar and its strip of icons both stay in the window; one of them is
    /// always out of sight. Taking the list out and putting it back would lose where it
    /// was scrolled to.
    private func sidebarPane(_ panes: WindowPanes) -> some View {
        let isFull = panes.showsFullSidebar
        return ZStack(alignment: .topLeading) {
            fullSidebar
                .frame(width: WindowPanes.sidebarWidth)
                .opacity(isFull ? 1 : 0)
                .allowsHitTesting(isFull)
                .hiddenFromAssistants(while: !isFull)
                .disabled(!isFull)
            SidebarRail(onSearch: nav.openSearch, onToggle: toggleSidebar)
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
            SearchOpener()
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            SidebarView(
                folders: environment.libraryFolders.sidebar.nodes,
                onRemoveFolder: { rootId in removeFolder(rootId: rootId) },
                onNewPlaylist: startNewPlaylist
            )
            // Below the list and not on it, where it would cover the last rows.
            SidebarImportProgressBar(progress: environment.libraryFolders.importProgress)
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
            .allowsHitTesting(visible)
            .hiddenFromAssistants(while: !visible)
            .disabled(!visible)
    }

    @ViewBuilder
    private var front: some View {
        if nav.detour != nil {
            takingFiles(detourScreen.frame(maxWidth: .infinity, maxHeight: .infinity))
                // How it comes in is up to `PaneSplit`, which waits until it is built.
                .transition(.asymmetric(insertion: .identity, removal: .opacity.animation(.easeOut(duration: 0.2))))
        }
    }

    /// Songs and folders can be dropped anywhere on it.
    private func takingFiles(_ content: some View) -> some View {
        content
            .background { FileDropArea(isTargeted: $isDropTargeted, onDrop: handleDrop) }
            .overlay { dropOverlay.animation(.easeInOut(duration: 0.15), value: isDropTargeted) }
    }

    private func toggleSidebar() {
        nav.toggleSidebar(tier)
    }

    @ViewBuilder
    private var dropOverlay: some View {
        if isDropTargeted {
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
