import XCTest

/// The side panel stands beside the list in a wide window. In a narrower one it is closed at
/// first and opens over the list, so what a test finds depends on the screen it runs on.
extension XCUIApplication {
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
}
