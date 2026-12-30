import XCTest

/// The first start, without a folder to look in or a single song: the welcome screen shows the
/// way to both, and steps aside as soon as there is music.
final class WelcomeFlowTests: XCTestCase {
    private var app: XCUIApplication!
    private var seedPath: String!
    private var runID: String!

    override func setUpWithError() throws {
        continueAfterFailure = false
        let identifier = UUID().uuidString
        runID = identifier
        seedPath = (NSTemporaryDirectory() as NSString).appendingPathComponent("macamp-welcome-\(identifier)")
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["UITEST_SEED_PATH"] = seedPath
        app.launchEnvironment["UITEST_RUN_ID"] = identifier
        app.launchEnvironment["UITEST_NO_MUSIC"] = "1"
        // The folder a test chooses has songs in it, which arrive a few at a time.
        app.launchEnvironment["UITEST_SEED_ALBUM_GRID"] = "import"
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
        if let seedPath { try? FileManager.default.removeItem(atPath: seedPath) }
        if let runID { UserDefaults().removePersistentDomain(forName: "com.example.macamp.uitest.\(runID)") }
    }

    func testChoosingAFolderEndsTheWelcome() {
        app.launch()
        XCTAssertTrue(element("welcome").waitForExistence(timeout: 30), "an empty library should be welcomed")
        snap("welcome")

        element("welcome.chooseFolder").click()

        XCTAssertTrue(element("welcome").waitForNonExistence(timeout: 20), "with a folder the welcome is over")
        XCTAssertTrue(app.staticTexts["Zulu Nights"].firstMatch.waitForExistence(timeout: 20), "and its songs show")
        snap("welcome-over")
    }

    func testSettingsLeadBackToTheWelcome() {
        app.launch()
        XCTAssertTrue(element("welcome").waitForExistence(timeout: 30))
        app.typeKey(",", modifierFlags: .command)
        XCTAssertTrue(element("preferences.window").waitForExistence(timeout: 10))
        app.closeSettings()
        XCTAssertTrue(element("welcome").waitForExistence(timeout: 10), "still nothing to play")
    }

    func testALibraryWithSongsIsNotWelcomed() {
        app.launchEnvironment["UITEST_NO_MUSIC"] = "0"
        app.launchEnvironment["UITEST_SEED_ALBUM_GRID"] = "0"
        app.launch()
        XCTAssertTrue(app.staticTexts["Aurora Anthem"].waitForExistence(timeout: 30))
        XCTAssertFalse(element("welcome").exists)
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func snap(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
