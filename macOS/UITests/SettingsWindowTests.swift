import XCTest

/// Settings on a screen of the main window: every page can be reached at any size of the
/// window, by pointer and by keyboard, a setting can be found by its name, and closing them
/// leads back to where they were opened from.
final class SettingsWindowTests: XCTestCase {
    private var app: XCUIApplication!
    private var seedPath: String!
    private var runID: String!

    /// The pages by their stable names, each with something that must be on it. A page that
    /// can be reached but is empty would otherwise pass.
    private let pages = [
        ("general", "preferences.updates.checkButton"),
        ("look", "preferences.look.artwork"),
        ("library", "preferences.online.covers"),
        ("playback", "output.devicePicker"),
        ("downloads", "preferences.downloads.formatPicker"),
        ("karaoke", "preferences.karaoke.toggle"),
        ("profiles", "preferences.profiles.toggle"),
        ("remote", "preferences.remote.toggle"),
        ("intelligence", "intelligence.masterToggle"),
    ]

    override func setUpWithError() throws {
        continueAfterFailure = false
        let identifier = UUID().uuidString
        runID = identifier
        seedPath = (NSTemporaryDirectory() as NSString).appendingPathComponent("macamp-uitest-\(identifier)")

        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["UITEST_SEED_PATH"] = seedPath
        app.launchEnvironment["UITEST_RUN_ID"] = identifier
        app.launch()

        XCTAssertTrue(element("player.bar").waitForExistence(timeout: 30), "main window should finish loading")
        app.typeKey(",", modifierFlags: .command)
        XCTAssertTrue(element("preferences.window").waitForExistence(timeout: 20), "⌘, should open Settings")
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
        if let seedPath { try? FileManager.default.removeItem(atPath: seedPath) }
        if let runID { UserDefaults().removePersistentDomain(forName: "com.example.macamp.uitest.\(runID)") }
    }

    func testEveryPageIsReachable() {
        assertEveryPageIsReachable("wide")
    }

    func testEveryPageIsReachableInTheSmallestWindow() {
        let window = app.windows.firstMatch
        let corner = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1))
            .withOffset(CGVector(dx: -2, dy: -2))
        corner.press(forDuration: 0.4, thenDragTo: corner.withOffset(CGVector(dx: -1200, dy: -900)))
        assertEveryPageIsReachable("small")
    }

    func testTheArrowKeysGoFromPageToPage() {
        app.selectSettingsSection("general")
        app.typeKey(.downArrow, modifierFlags: [])
        XCTAssertTrue(isChosen("look"), "the arrow should lead to the next page")
        app.typeKey(.upArrow, modifierFlags: [])
        XCTAssertTrue(isChosen("general"), "and back again")
    }

    func testASettingIsFoundByItsName() {
        let find = element("settings.find")
        XCTAssertTrue(find.waitForExistence(timeout: 10))
        find.click()
        find.typeText("covers")
        XCTAssertTrue(
            element("preferences.online.covers").waitForExistence(timeout: 10),
            "the switch should be there to use, without going to its page"
        )
        XCTAssertFalse(element("preferences.updates.checkButton").exists, "and nothing that was not looked for")

        find.typeText("zzz")
        XCTAssertTrue(element("settings.nothingFound").waitForExistence(timeout: 10))
    }

    func testClosingLeadsBackToWhatWasThere() {
        app.closeSettings()
        XCTAssertFalse(element("preferences.window").exists)
        XCTAssertTrue(app.staticTexts["Aurora Anthem"].waitForExistence(timeout: 10), "the songs should be back")

        app.typeKey(",", modifierFlags: .command)
        XCTAssertTrue(element("preferences.window").waitForExistence(timeout: 10))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(waitUntil { !self.element("preferences.window").exists }, "Esc should close them too")
    }

    /// The tube theme brings its amplifier to the full player, keeps the cassette deck in
    /// reach, and lets go of all of it when the neon one is chosen again.
    func testTheTubeThemeCanBeChosenAndLeftAgain() {
        app.selectSettingsSection("look")
        let tube = element("preferences.look.theme.tube")
        XCTAssertTrue(tube.waitForExistence(timeout: 15), "the Look page should offer the themes")
        tube.click()
        app.closeSettings()

        element("player.cover").click()
        XCTAssertTrue(element("nowPlaying.amplifier").waitForExistence(timeout: 10), "an amplifier, not a tape deck")
        element("nowPlaying.flipDeck").click()
        XCTAssertTrue(element("nowPlaying.cassette").waitForExistence(timeout: 10), "the deck is one press away")
        element("nowPlaying.flipDeck").click()
        XCTAssertTrue(element("nowPlaying.amplifier").waitForExistence(timeout: 10))
        element("nowPlaying.close").click()

        app.typeKey(",", modifierFlags: .command)
        app.selectSettingsSection("look")
        element("preferences.look.theme.neon").click()
        app.closeSettings()
        element("player.cover").click()
        XCTAssertTrue(element("nowPlaying.cassette").waitForExistence(timeout: 10))
        XCTAssertFalse(element("nowPlaying.flipDeck").exists)
    }

    /// The Sparkle wiring's user-visible contract: a real update check can be started.
    func testCheckForUpdatesButtonIsEnabled() {
        app.selectSettingsSection("general")
        let button = element("preferences.updates.checkButton")
        XCTAssertTrue(button.waitForExistence(timeout: 15), "the General page should host a check button")
        XCTAssertTrue(button.isEnabled, "Check for Updates should be live once Sparkle's updater has started")
    }

    /// Looking covers up sends artist and album names out, so the listener must be able to
    /// stop it.
    func testOnlineAlbumCoversAreOnUntilTurnedOff() {
        app.selectSettingsSection("library")
        let toggle = element("preferences.online.covers")
        XCTAssertTrue(toggle.waitForExistence(timeout: 15), "the Library page should offer album covers")
        app.scrollSettings(to: toggle)
        XCTAssertEqual(toggle.value as? Int, 1)
        toggle.click()
        XCTAssertTrue(waitUntil { toggle.value as? Int == 0 }, "the switch turns off")
    }
}

// MARK: - Helpers

private extension SettingsWindowTests {
    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    func isChosen(_ page: String) -> Bool {
        waitUntil { self.element("preferences.section.\(page)").isSelected }
    }

    func waitUntil(timeout: TimeInterval = 10, _ condition: @escaping () -> Bool) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    func assertEveryPageIsReachable(_ size: String) {
        let window = app.windows.firstMatch
        for (page, content) in pages {
            app.selectSettingsSection(page)
            XCTAssertTrue(element(content).waitForExistence(timeout: 15), "\(page) should host \(content)")
            let form = app.settingsPage
            XCTAssertGreaterThan(form.frame.width, 300, "\(page) should have room for its settings")
            XCTAssertLessThanOrEqual(form.frame.maxX, window.frame.maxX + 2, "\(page) should fit the window")
            let capture = XCTAttachment(screenshot: window.screenshot())
            capture.name = "settings-\(page)-\(size)"
            capture.lifetime = .keepAlways
            add(capture)
        }
    }
}
