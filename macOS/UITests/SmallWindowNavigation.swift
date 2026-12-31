import XCTest

/// The window is as big as the screen, so what a test finds depends on where it runs. On a small
/// one the side panel is closed at first and opens over the page instead of beside it, and the
/// sidebar has to be scrolled.
extension XCUIApplication {
    /// The same limit as `WindowPanes.panelFloatsBelow`.
    private var sidePanelCoversThePage: Bool {
        windows.firstMatch.frame.width < 1180
    }

    /// The panel's tabs, which are there for as long as the panel is.
    var sidePanelTabs: XCUIElement {
        descendants(matching: .any).matching(identifier: "rightPanel.tabPicker").firstMatch
    }

    /// The button that opens and closes the panel. Over the list, the panel covers the one
    /// it was opened with and has its own.
    var sidePanelButton: XCUIElement? {
        buttons.matching(identifier: "rightPanel.toggle").allElementsBoundByIndex.last(where: \.isHittable)
    }

    func openSidePanel(file: StaticString = #filePath, line: UInt = #line) {
        let first = buttons.matching(identifier: "rightPanel.toggle").firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 30), "every screen has the button", file: file, line: line)
        if !sidePanelTabs.waitForExistence(timeout: 1) { first.click() }
        XCTAssertTrue(sidePanelTabs.waitForExistence(timeout: 10), "the panel should open", file: file, line: line)
    }

    /// Puts the panel away where the page cannot be reached behind it.
    @MainActor
    func uncoverThePage(file: StaticString = #filePath, line: UInt = #line) {
        guard sidePanelCoversThePage, sidePanelTabs.exists else { return }
        sidePanelButton?.click()
        XCTAssertTrue(sidePanelTabs.waitForNonExistence(timeout: 10), "the panel should close", file: file, line: line)
    }

    /// Brings a row of the sidebar's list into sight. Below the list stand the rows at its foot,
    /// and a click on a row behind them would go to those.
    func scrollSidebar(to row: XCUIElement) {
        let list = descendants(matching: .any).matching(identifier: "sidebar.list").firstMatch
        for _ in 0 ..< 12 where !list.frame.contains(row.frame) {
            list.scroll(byDeltaX: 0, deltaY: -40)
        }
    }
}
