import XCTest

/// The Downloads screen: it opens from the sidebar and from the File menu, and its field
/// answers for what is typed into it.
///
/// Deliberately drives no download: spawning yt-dlp from an XCUITest would put a real
/// network transfer inside a UI smoke run. The queue's own behaviour is covered
/// hermetically by `DownloadsTests` and `ViewModelTests`; what only a running app can
/// prove is that these surfaces exist and are reachable.
final class DownloadsFlowTests: XCTestCase {
    private var app: XCUIApplication!
    private var seedPath: String!
    private var runID: String!

    override func setUpWithError() throws {
        continueAfterFailure = false
        let identifier = UUID().uuidString
        runID = identifier
        seedPath = (NSTemporaryDirectory() as NSString)
            .appendingPathComponent("macamp-downloads-uitest-\(identifier)")
        app = XCUIApplication()
        app.launchEnvironment["UITEST_SEED_PATH"] = seedPath
        app.launchEnvironment["UITEST_RUN_ID"] = identifier
        app.launchEnvironment["UITEST_PRESERVE_DATABASE"] = "1"
        app.launchArguments += [
            "-com.example.macamp.settings.karaokeEnabled", "NO",
            "-com.example.macamp.settings.profilesEnabled", "NO",
        ]
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
        if let seedPath { try? FileManager.default.removeItem(atPath: seedPath) }
        if let runID { UserDefaults().removePersistentDomain(forName: "com.example.macamp.uitest.\(runID)") }
    }

    func testDownloadsDestinationOpensItsScreen() {
        app.launch()
        click("sidebar.row.downloads")

        XCTAssertTrue(
            element("downloads.queue.pauseButton").waitForExistence(timeout: 15),
            "the Downloads screen should show its pause button even when nothing is queued"
        )
        XCTAssertTrue(element("downloads.link.field").exists, "and the field that takes the links")
        XCTAssertFalse(element("downloads.link.add").isEnabled, "which has nothing to add yet")
    }

    /// From the File menu a link can be typed straight away, whatever screen is open.
    func testTheFileMenuLeadsIntoTheLinkField() {
        app.launch()
        XCTAssertTrue(element("sidebar.row.downloads").waitForExistence(timeout: 30))
        app.menuBars.menuBarItems["File"].click()
        app.menuItems["Add YouTube Links…"].click()

        let field = element("downloads.link.field")
        XCTAssertTrue(field.waitForExistence(timeout: 15))
        app.typeText("not a link")
        XCTAssertEqual(field.value as? String, "not a link")
    }

    /// Lines that are no links must queue nothing, and be named.
    func testPastingGarbageReportsSkippedLinesAndQueuesNothing() {
        app.launch()
        click("sidebar.row.downloads")
        click("downloads.link.field")
        app.typeText("hello there, not a link")
        click("downloads.link.add")

        XCTAssertTrue(
            element("downloads.link.report").waitForExistence(timeout: 15),
            "junk should still be answered"
        )
        XCTAssertTrue(element("downloads.link.skipped").exists, "the refused lines should be listed by name")
        // The waiting downloads and the running ones are counted separately.
        XCTAssertTrue(element("downloads.queue.row.0").waitForNonExistence(timeout: 5))
        XCTAssertTrue(element("downloads.queue.activeRow.0").waitForNonExistence(timeout: 5))

        click("downloads.link.dismiss")
        XCTAssertTrue(element("downloads.link.report").waitForNonExistence(timeout: 5))
    }

    func testAFailedDownloadIsListedAndCanBeTriedAgain() throws {
        // The isolated QA bundle omits yt-dlp, making the preflight fail locally.
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MACAMP_TEST_MISSING_DOWNLOAD_TOOL"] == "1")
        app.launch()
        click("sidebar.row.downloads")
        click("downloads.link.field")
        app.typeText("https://www.youtube.com/watch?v=dQw4w9WgXcQ")
        click("downloads.link.add")
        XCTAssertTrue(element("downloads.failed.0.reason").waitForExistence(timeout: 15))
        addCapture("Failed download")

        click("downloads.failed.0.retry")
        XCTAssertTrue(element("downloads.failed.0.reason").waitForExistence(timeout: 15))
        XCTAssertFalse(element("downloads.failed.1.reason").waitForExistence(timeout: 3), "it failed again, not twice")
    }

    func testLyricsShowProgressAndHTTPFailure() {
        app.launchEnvironment["UITEST_LYRICS_HTTP_FAILURE"] = "1"
        app.launch()
        let play = app.buttons["library.playAll"].firstMatch
        XCTAssertTrue(play.waitForExistence(timeout: 30))
        play.click()
        // After the click: over the list, the panel would cover the key.
        app.openSidePanel()

        XCTAssertTrue(element("lyrics.fetch.progress").waitForExistence(timeout: 5))
        addCapture("Lyrics fetch in progress")
        let failure = element("lyrics.fetch.failure")
        XCTAssertTrue(failure.waitForExistence(timeout: 15))
        let message = (failure.value as? String) ?? failure.label
        XCTAssertTrue(message.contains("503"), message)
        addCapture("Lyrics HTTP failure")
        click("lyrics.fetch")
        XCTAssertTrue(element("lyrics.fetch.progress").waitForExistence(timeout: 5))
    }

    private func addCapture(_ name: String) {
        let capture = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        capture.name = name
        capture.lifetime = .keepAlways
        add(capture)
    }

    // MARK: - Helpers

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Waits for HITTABILITY, not merely existence, before clicking.
    ///
    /// `waitForExistence` returns as soon as the element is in the accessibility tree,
    /// which for a sidebar row is before the list has settled — clicking then resolves
    /// against a container with no hit point ("Unable to find hit point for
    /// ScrollView"), which is a flake rather than a defect. Observed once on the
    /// Downloads row while the two sibling tests doing the identical thing passed.
    private func click(_ identifier: String, timeout: TimeInterval = 30) {
        let target = element(identifier)
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "missing \(identifier)")
        let hittable = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isHittable == true"),
            object: target
        )
        XCTAssertEqual(
            XCTWaiter().wait(for: [hittable], timeout: timeout),
            .completed,
            "\(identifier) never became hittable"
        )
        target.click()
    }
}
