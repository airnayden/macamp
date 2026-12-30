import CoreGraphics
@testable import MacAMP
import Testing

@Suite("Window panes")
struct WindowPanesTests {
    private func panes(
        _ tier: WindowPanes.Tier,
        sidebar: Bool = true,
        panel: Bool = true,
        floats: Bool = false
    ) -> WindowPanes {
        WindowPanes(
            tier: tier,
            sidebarOpen: sidebar,
            panelOpen: panel,
            sidebarFloats: floats,
            panelFloats: floats
        )
    }

    @Test("the width of the window decides how much stands beside the list")
    func tiers() {
        #expect(WindowPanes.Tier(width: 880) == .small)
        #expect(WindowPanes.Tier(width: 979) == .small)
        #expect(WindowPanes.Tier(width: 980) == .medium)
        #expect(WindowPanes.Tier(width: 1179) == .medium)
        #expect(WindowPanes.Tier(width: 1180) == .wide)
    }

    @Test("a wide window follows the listener's own choices")
    func wide() {
        let open = panes(.wide)
        #expect(open.showsFullSidebar && open.showsPanel)
        #expect(open.leading == WindowPanes.sidebarWidth)
        #expect(open.trailing == WindowPanes.panelWidth)

        let closed = panes(.wide, sidebar: false, panel: false)
        #expect(!closed.showsFullSidebar && !closed.showsPanel)
        #expect(closed.leading == WindowPanes.railWidth)
        #expect(closed.trailing == 0)
    }

    @Test("a pane without room of its own opens over the list and takes nothing from it")
    func floating() {
        let medium = panes(.medium, floats: true)
        #expect(medium.isPanelOverContent && medium.showsPanel)
        #expect(!medium.isSidebarOverContent)
        #expect(medium.leading == WindowPanes.sidebarWidth)
        #expect(medium.trailing == 0)

        let small = panes(.small, floats: true)
        #expect(small.isPanelOverContent && small.isSidebarOverContent)
        #expect(small.leading == WindowPanes.railWidth)
        #expect(small.trailing == 0)
    }

    @Test("a pane that is open in a wide window does not cover the list in a narrow one")
    func narrowingClosesPanes() {
        #expect(!panes(.medium).showsPanel)
        #expect(!panes(.small).showsPanel)
        #expect(!panes(.small).showsFullSidebar)
    }

    @Test("even the narrowest window leaves the list room for all of its standard columns")
    func roomForTheList() {
        let narrow = panes(.small)
        let list = SongColumns(width: 880 - narrow.leading - 2 * ScreenMetrics.inset)
        #expect(Set(list.shown) == SongColumn.standard)
        let crowded = panes(.wide)
        #expect(WindowPanes.panelFloatsBelow - crowded.leading - crowded.trailing >= 600)
    }

    @Test("toggling acts on the pane the listener can see at this width")
    @MainActor
    func toggles() {
        let nav = NavigationModel()
        nav.sidebarVisibility = .all
        nav.showRightPanel = true

        nav.toggleSidebar(.small)
        nav.toggleRightPanel(.medium)
        #expect(nav.floatsSidebar && nav.floatsRightPanel)
        #expect(nav.sidebarVisibility == .all && nav.showRightPanel)

        nav.toggleSidebar(.wide)
        nav.toggleRightPanel(.wide)
        #expect(nav.sidebarVisibility == .detailOnly && !nav.showRightPanel)
    }

    @Test("asking for a tab of the panel shows it at any width")
    @MainActor
    func reveal() {
        let nav = NavigationModel()
        nav.showRightPanel = false

        nav.revealRightPanel(.lyrics)

        for tier in [WindowPanes.Tier.small, .medium, .wide] {
            #expect(nav.panes(tier).showsPanel)
        }
        #expect(nav.rightPanelTab == .lyrics)
    }
}

@Suite("Stage picture")
struct StageGeometryTests {
    @Test(
        "the artwork fills every window without a gap or a squeeze",
        arguments: [
            CGSize(width: 880, height: 560),
            CGSize(width: 1440, height: 900),
            CGSize(width: 1000, height: 1400),
        ]
    )
    func fills(size: CGSize) {
        let frame = StageGeometry.frame(in: size)

        #expect(frame.minX <= 0.001 && frame.minY <= 0.001)
        #expect(frame.maxX >= size.width - 0.001 && frame.maxY >= size.height - 0.001)
        #expect(abs(frame.height / frame.width - StageGeometry.aspect) < 0.0001)
    }

    @Test("a wide window loses more of the street than of the sky")
    func keepsTheTop() {
        let size = CGSize(width: 1600, height: 700)
        let frame = StageGeometry.frame(in: size)

        #expect(-frame.minY < frame.maxY - size.height)
    }
}
