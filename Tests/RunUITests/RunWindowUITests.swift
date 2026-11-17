import XCTest

final class RunWindowUITests: XCTestCase {
    private var app: XCUIApplication!
    private var launchLogURL: URL!

    private var commandField: XCUIElement { app.textFields[UITestingContract.commandFieldIdentifier] }
    private var okButton: XCUIElement { app.buttons[UITestingContract.okButtonIdentifier] }
    private var suggestionList: XCUIElement { app.tables[UITestingContract.suggestionListIdentifier] }

    override func setUpWithError() throws {
        continueAfterFailure = false
        launchLogURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("run-ui-test-launches-\(UUID().uuidString).log")

        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)"]
        app.launchEnvironment[UITestingContract.launchLogPathEnvironmentKey] = launchLogURL.path
        app.launchEnvironment[UITestingContract.historyEnvironmentKey] = ["alpha-one", "alpha-two", "alpha-three"]
            .joined(separator: UITestingContract.historyEntrySeparator)
        app.launch()

        XCTAssertTrue(commandField.waitForExistence(timeout: 10))
        commandField.click()
    }

    override func tearDownWithError() throws {
        app.terminate()
        try? FileManager.default.removeItem(at: launchLogURL)
    }

    // MARK: Shift indicator

    func testHoldingShiftMarksOKButtonAsLaunchingNewInstance() {
        XCTAssertFalse(okButtonAnnouncesNewInstance)

        XCUIElement.perform(withKeyModifiers: .shift) {
            waitUntil("OK announces a new instance") { okButtonAnnouncesNewInstance }
        }

        waitUntil("OK stops announcing a new instance") { !okButtonAnnouncesNewInstance }
    }

    func testHoldingShiftKeepsHighlightedSuggestion() {
        app.typeText("alpha")
        app.typeKey(.downArrow, modifierFlags: [])
        waitUntil("first suggestion is previewed") { commandText == "alpha-one" }

        XCUIElement.perform(withKeyModifiers: .shift) {
            waitUntil("OK announces a new instance") { okButtonAnnouncesNewInstance }

            XCTAssertEqual(commandText, "alpha-one")
            XCTAssertTrue(suggestionRow(0).isSelected)
        }
    }

    // MARK: Suggestions

    func testArrowDownOnClosedListHighlightsFirstSuggestion() {
        app.typeKey(.downArrow, modifierFlags: [])

        waitUntil("first suggestion is previewed") { commandText == "alpha-one" }
        XCTAssertTrue(suggestionRow(0).isSelected)
    }

    func testTabAcceptsFirstSuggestionWhenNothingIsHighlighted() {
        app.typeText("alpha")
        waitUntil("suggestions are listed") { suggestionList.tableRows.count == 3 }

        app.typeKey(.tab, modifierFlags: [])

        waitUntil("first suggestion is accepted") { commandText == "alpha-one" }
        waitUntil("suggestion list closes") { !suggestionList.exists }
    }

    // MARK: Launching

    func testEnterOpensAppNormally() {
        app.typeText("calculator")
        app.typeKey(.return, modifierFlags: [])

        waitUntil("an app launch is recorded") { launchLog.count == 1 }
        XCTAssertTrue(launchLog[0].hasPrefix("open "), launchLog[0])
        XCTAssertTrue(launchLog[0].contains("Calculator.app"), launchLog[0])
    }

    func testShiftEnterLaunchesNewAppInstance() {
        app.typeText("calculator")
        app.typeKey(.return, modifierFlags: .shift)

        waitUntil("an app launch is recorded") { launchLog.count == 1 }
        XCTAssertTrue(launchLog[0].hasPrefix("openNewInstance "), launchLog[0])
        XCTAssertTrue(launchLog[0].contains("Calculator.app"), launchLog[0])
    }

    func testShiftClickOnOKLaunchesNewAppInstance() {
        app.typeText("calculator")

        XCUIElement.perform(withKeyModifiers: .shift) {
            okButton.click()
        }

        waitUntil("an app launch is recorded") { launchLog.count == 1 }
        XCTAssertTrue(launchLog[0].hasPrefix("openNewInstance "), launchLog[0])
    }

    func testShiftEnterOpensDirectoryNormally() {
        app.typeText("/Applications")
        app.typeKey(.return, modifierFlags: .shift)

        waitUntil("a launch is recorded") { launchLog.count == 1 }
        XCTAssertEqual(launchLog[0], "open file:///Applications/")
    }

    // MARK: Helpers

    private var commandText: String {
        commandField.value as? String ?? ""
    }

    private var okButtonAnnouncesNewInstance: Bool {
        okButton.value as? String == UITestingContract.okButtonNewInstanceValue
    }

    private var launchLog: [String] {
        let contents = (try? String(contentsOf: launchLogURL, encoding: .utf8)) ?? ""
        return contents.split(separator: "\n").map(String.init)
    }

    private func suggestionRow(_ index: Int) -> XCUIElement {
        suggestionList.tableRows.element(boundBy: index)
    }

    private func waitUntil(
        _ expectation: String,
        timeout: TimeInterval = 5,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ condition: () -> Bool
    ) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        XCTFail("Timed out waiting until \(expectation)", file: file, line: line)
    }
}
