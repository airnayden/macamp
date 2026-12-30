import XCTest

/// Search worked from the keyboard: over the full player, for a command, and as a list of
/// songs that stays until it is put away.
final class SearchFlowTests: XCTestCase {
    private static let first = "Attic Take"
    private static let wanted = "Nested Encore"

    private var app: XCUIApplication!
    private var seedPath: String!
    private var runID: String!

    override func setUpWithError() throws {
        continueAfterFailure = false
        let identifier = UUID().uuidString
        runID = identifier
        seedPath = (NSTemporaryDirectory() as NSString).appendingPathComponent("macamp-search-uitest-\(identifier)")
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)"]
        app.launchEnvironment["UITEST_SEED_PATH"] = seedPath
        app.launchEnvironment["UITEST_RUN_ID"] = identifier
        app.launchEnvironment["UITEST_SEED_FOLDER_TREE"] = "1"
        app.launch()
        XCTAssertTrue(app.staticTexts[Self.first].firstMatch.waitForExistence(timeout: 30))
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
        if let seedPath { try? FileManager.default.removeItem(atPath: seedPath) }
        if let runID { UserDefaults().removePersistentDomain(forName: "com.example.macamp.uitest.\(runID)") }
    }

    /// Space plays and pauses everywhere else, so it has to reach the field here.
    func testCommandFFindsASongOverTheFullPlayer() {
        app.staticTexts[Self.first].firstMatch.doubleClick()
        element("player.cover").click()
        XCTAssertTrue(element("nowPlaying.screen").waitForExistence(timeout: 10))

        app.typeKey("f", modifierFlags: .command)
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.typeText("nested enc")
        XCTAssertEqual(field.value as? String, "nested enc")
        XCTAssertTrue(result("search.song.", says: Self.wanted).waitForExistence(timeout: 10))
        capture("A song found over the full player")

        app.typeText("\r")
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        XCTAssertTrue(says(Self.wanted, "nowPlaying.title"), "Return plays what was found")
    }

    func testACommandOpensAScreen() {
        app.typeKey("f", modifierFlags: .command)
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.typeText("que")
        XCTAssertTrue(element("search.command.screen.queue").waitForExistence(timeout: 10))
        app.typeText("\r")

        XCTAssertTrue(element("queue.view").waitForExistence(timeout: 10))
        XCTAssertFalse(field.exists)
    }

    func testEscapeForgetsWhatWasTyped() {
        app.typeKey("f", modifierFlags: .command)
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.typeText("qqqq")
        XCTAssertTrue(element("search.nothing").waitForExistence(timeout: 10))
        capture("Nothing found")

        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[Self.first].firstMatch.exists, "the screen under it is as it was")

        app.typeKey("f", modifierFlags: .command)
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String ?? "", "")
    }

    func testFoundSongsStayAsAListUntilTheyArePutAway() {
        findFixtureSongs()
        element("sidebar.search.clear").click()
        XCTAssertTrue(rows.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Songs"].firstMatch.exists)

        findFixtureSongs()
        element("sidebar.row.queue").click()
        XCTAssertTrue(element("queue.view").waitForExistence(timeout: 10), "another screen takes its place")
        XCTAssertFalse(rows.firstMatch.exists)
        XCTAssertFalse(element("sidebar.search.clear").exists)
    }

    func testAHeadingSortsFoundSongsAndTurnsThemRound() {
        findFixtureSongs()
        element("songs.sort.title").click()
        XCTAssertTrue(element("songs.sort.title").waitForExistence(timeout: 5))
        let sorted = rowNames()
        XCTAssertGreaterThan(sorted.count, 1)

        element("songs.sort.title").click()

        let turned = expectation(for: NSPredicate { _, _ in self.rowNames() == sorted.reversed() }, evaluatedWith: nil)
        wait(for: [turned], timeout: 10)
    }

    // MARK: - Helpers

    private func rowNames() -> [String] {
        (0 ..< rows.count).map { rows.element(boundBy: $0).identifier }
    }

    private func findFixtureSongs() {
        element("sidebar.search").click()
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.typeText("fixture artist")
        XCTAssertTrue(element("search.showList").waitForExistence(timeout: 10))
        element("search.showList").click()
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(field.exists)
        capture("Found songs as a list")
    }

    private var field: XCUIElement {
        app.textFields["library.searchField"]
    }

    private var rows: XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'searchResults.row.'"))
    }

    private func result(_ prefix: String, says text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND (label CONTAINS %@ OR value CONTAINS %@)", prefix, text, text
        )).firstMatch
    }

    private func says(_ text: String, _ identifier: String) -> Bool {
        app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == %@ AND (value == %@ OR label == %@)", identifier, text, text)
        ).firstMatch.waitForExistence(timeout: 10)
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
