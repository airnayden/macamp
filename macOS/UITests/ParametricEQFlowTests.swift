import XCTest

/// Covers the parametric editor's two entry points.
///
/// Both assertions are reachability checks, not behaviour checks: the editor's
/// logic is pinned by `ParametricEQViewModelTests` in PlayerCore, and what a UI
/// test can add here is that the controls are actually on screen and hittable —
/// a view model wired to nothing passes every unit test.
final class ParametricEQFlowTests: XCTestCase {
    private var app: XCUIApplication!
    private var seedPath: String!
    private var runID: String!

    /// Seeded like every other suite, so it runs against a throwaway library and
    /// defaults rather than whatever the machine's own MacAMP has stored.
    override func setUpWithError() throws {
        continueAfterFailure = false
        let identifier = UUID().uuidString
        runID = identifier
        seedPath = (NSTemporaryDirectory() as NSString).appendingPathComponent("macamp-eq-uitest-\(identifier)")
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

    /// The Sound key of the player bar opens the Sound screen, and "Tune for your headphones"
    /// there opens the sheet.
    private func headphoneSwitch() -> XCUIElement {
        for identifier in ["player.eqToggle", "sound.headphones"] {
            let key = element(identifier)
            XCTAssertTrue(key.waitForExistence(timeout: 30), "\(identifier) should be there")
            key.click()
        }
        let modeToggle = element("eq.modeToggle")
        XCTAssertTrue(modeToggle.waitForExistence(timeout: 15))
        return modeToggle
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    func testTheHeadphoneSheetHostsTheSwitch() {
        XCTAssertTrue(headphoneSwitch().isHittable)
    }

    /// Switching it on must reveal the editor. A switch that changes a flag and nothing
    /// visible would satisfy the assertion above on its own.
    func testSwitchingItOnRevealsTheEditor() {
        headphoneSwitch().click()

        let importButton = app.descendants(matching: .any)
            .matching(identifier: "eq.parametric.import").firstMatch
        XCTAssertTrue(importButton.waitForExistence(timeout: 15))

        let addBand = app.descendants(matching: .any)
            .matching(identifier: "eq.parametric.addBand").firstMatch
        XCTAssertTrue(addBand.waitForExistence(timeout: 5))
    }
}
