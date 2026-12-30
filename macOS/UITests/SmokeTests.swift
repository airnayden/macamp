import XCTest

final class SmokeTests: XCTestCase {
    private var app: XCUIApplication!
    private var seedPath: String!
    private var runID: String!

    /// Seeded like every other suite, so it runs against a throwaway library and
    /// defaults rather than whatever the machine's own MacAMP has stored.
    override func setUpWithError() throws {
        continueAfterFailure = false
        let identifier = UUID().uuidString
        runID = identifier
        seedPath = (NSTemporaryDirectory() as NSString).appendingPathComponent("macamp-smoke-uitest-\(identifier)")
        app = XCUIApplication()
        app.launchEnvironment["UITEST_SEED_PATH"] = seedPath
        app.launchEnvironment["UITEST_RUN_ID"] = identifier
        app.launch()
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
        if let seedPath { try? FileManager.default.removeItem(atPath: seedPath) }
        if let runID { UserDefaults().removePersistentDomain(forName: "com.example.macamp.uitest.\(runID)") }
    }

    func testAppLaunchesMainWindowExists() {
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 30))
    }

    func testAlbumsSidebarSwitchesContent() {
        let albumsRow = app.descendants(matching: .any)
            .matching(identifier: "sidebar.row.albums").firstMatch
        XCTAssertTrue(albumsRow.waitForExistence(timeout: 30))
        albumsRow.click()
        let albumsView = app.descendants(matching: .any)
            .matching(identifier: "albums.view").firstMatch
        XCTAssertTrue(albumsView.waitForExistence(timeout: 15))
    }

    func testLyricsSidebarSwitchesContent() {
        let lyricsRow = app.descendants(matching: .any)
            .matching(identifier: "sidebar.row.lyrics").firstMatch
        XCTAssertTrue(lyricsRow.waitForExistence(timeout: 30))
        lyricsRow.click()
        let lyricsView = app.descendants(matching: .any)
            .matching(identifier: "lyrics.view").firstMatch
        XCTAssertTrue(lyricsView.waitForExistence(timeout: 15))
    }

    func testQueueSidebarRowFollowsStats() {
        let statsRow = app.descendants(matching: .any)
            .matching(identifier: "sidebar.row.stats").firstMatch
        let queueRow = app.descendants(matching: .any)
            .matching(identifier: "sidebar.row.queue").firstMatch
        XCTAssertTrue(statsRow.waitForExistence(timeout: 30))
        XCTAssertTrue(queueRow.waitForExistence(timeout: 30))
        XCTAssertGreaterThan(queueRow.frame.minY, statsRow.frame.minY)
    }

    func testQueueSidebarSwitchesContent() {
        let queueRow = app.descendants(matching: .any)
            .matching(identifier: "sidebar.row.queue").firstMatch
        XCTAssertTrue(queueRow.waitForExistence(timeout: 30))
        queueRow.click()
        let queueView = app.descendants(matching: .any)
            .matching(identifier: "queue.view").firstMatch
        XCTAssertTrue(queueView.waitForExistence(timeout: 15))
    }

    /// The album's tab is only there while an album is picked, and the queue has a screen of
    /// its own.
    func testRightPanelShowsLyricsAndTheSong() {
        let picker = app.descendants(matching: .any)
            .matching(identifier: "rightPanel.tabPicker").firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 30))
        for (tab, isThere) in ["lyrics": true, "about": true, "album": false, "queue": false] {
            let element = app.descendants(matching: .any)
                .matching(identifier: "rightPanel.tab.\(tab)").firstMatch
            XCTAssertEqual(element.waitForExistence(timeout: isThere ? 15 : 1), isThere, "right-panel tab \(tab)")
        }
    }

    /// The button moves to the edge of the window while the panel is closed.
    func testRightPanelClosesAndOpensAgain() {
        let picker = app.descendants(matching: .any)
            .matching(identifier: "rightPanel.tabPicker").firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 30))
        let button = app.buttons["rightPanel.toggle"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        button.click()
        XCTAssertTrue(picker.waitForNonExistence(timeout: 10))
        button.click()
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
    }

    func testPlayerBarExists() {
        let bar = app.descendants(matching: .any)
            .matching(identifier: "player.bar").firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 30))
    }

    func testSearchFieldAcceptsInput() {
        let opener = app.buttons["sidebar.search"]
        XCTAssertTrue(opener.waitForExistence(timeout: 30))
        opener.click()
        let field = app.textFields["library.searchField"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        app.typeText("smoke")
        XCTAssertEqual(field.value as? String, "smoke")
    }
}
