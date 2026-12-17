import XCTest

extension XCUIApplication {
    /// Types `text` into the Assistant's request field and checks that it landed.
    ///
    /// A click on that field does not give it keyboard focus under XCUITest (measured
    /// in `AIChatE2EUITests+Harness`, `grantFocus(to:via:)`); `field.typeText` then
    /// fails the test outright. What works is clicking its key-view successor, the
    /// submit button, and stepping back with Shift-Tab. The submit button is disabled
    /// while the field is empty, and every retry clears the field first, so that click
    /// never submits.
    func typeIntoAssistantPrompt(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let field = descendants(matching: .any).matching(identifier: "assistant.promptField").firstMatch
        let submit = descendants(matching: .any).matching(identifier: "assistant.submitButton").firstMatch
        XCTAssertTrue(
            field.waitForExistence(timeout: 30),
            "the request field should be on screen",
            file: file,
            line: line
        )
        for attempt in 0 ..< 8 {
            if attempt > 0 {
                typeKey("a", modifierFlags: .command)
                typeKey(.delete, modifierFlags: [])
            }
            field.click()
            if submit.exists {
                submit.click()
                typeKey(.tab, modifierFlags: .shift)
            }
            typeText(text)
            // A fresh expectation each round: XCTest lets one be waited on only once.
            let landed = XCTNSPredicateExpectation(
                predicate: NSPredicate { _, _ in (field.value as? String)?.contains(text) == true },
                object: nil
            )
            if XCTWaiter().wait(for: [landed], timeout: 3) == .completed { return }
        }
        let tree = XCTAttachment(string: debugDescription)
        tree.name = "type-failure-assistant.promptField"
        tree.lifetime = .keepAlways
        XCTContext.runActivity(named: "Accessibility tree") { $0.add(tree) }
        XCTFail("the request field never accepted the typed text", file: file, line: line)
    }
}
