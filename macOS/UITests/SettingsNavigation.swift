import XCTest

/// Settings are a screen of the main window: opened with ⌘, and closed again with the key at
/// its top right, which leads back to whatever was there before.
extension XCUIApplication {
    /// Goes to one kind of settings by its stable name, whatever language the app speaks.
    func selectSettingsSection(_ section: String, file: StaticString = #filePath, line: UInt = #line) {
        activate()
        let key = descendants(matching: .any).matching(identifier: "preferences.section.\(section)").firstMatch
        XCTAssertTrue(key.waitForExistence(timeout: 20), "Settings should offer \(section)", file: file, line: line)
        XCTAssertTrue(key.isHittable, "\(section) should be reachable", file: file, line: line)
        key.click()
        let chosen = XCTNSPredicateExpectation(predicate: NSPredicate(format: "selected == true"), object: key)
        XCTAssertEqual(
            XCTWaiter().wait(for: [chosen], timeout: 10), .completed,
            "\(section) should be the page that is shown", file: file, line: line
        )
    }

    /// Everything on the page that is shown.
    var settingsPage: XCUIElement {
        descendants(matching: .any).matching(identifier: "preferences.form").firstMatch
    }

    /// Scrolls the page until the element can be clicked.
    ///
    /// The page goes on behind the player bar, and what stands there still counts as
    /// hittable. So it has to come up above the bar as well.
    func scrollSettings(to element: XCUIElement) {
        let bar = descendants(matching: .any).matching(identifier: "player.bar").firstMatch
        for _ in 0 ..< 12 where !element.isHittable || (bar.exists && element.frame.maxY > bar.frame.minY) {
            settingsPage.scroll(byDeltaX: 0, deltaY: -120)
        }
    }

    /// Leaves Settings, or Sound, for where it was opened from.
    func closeSettings(file: StaticString = #filePath, line: UInt = #line) {
        let close = descendants(matching: .any).matching(identifier: "detour.close").firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 10), "the screen should have a way back", file: file, line: line)
        close.click()
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: close)
        XCTAssertEqual(
            XCTWaiter().wait(for: [gone], timeout: 10),
            .completed,
            "and it should lead back",
            file: file,
            line: line
        )
    }
}
