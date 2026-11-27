/// Names shared between the app and its UI tests; this file is compiled into both targets.
enum UITestingContract {
    static let launchLogPathEnvironmentKey = "RUN_UI_TEST_LAUNCH_LOG_PATH"
    static let historyEnvironmentKey = "RUN_UI_TEST_HISTORY"
    static let historyEntrySeparator = "\n"

    static let commandFieldIdentifier = "commandField"
    static let suggestionListIdentifier = "suggestionList"
    static let okButtonIdentifier = "okButton"
    static let cancelButtonIdentifier = "cancelButton"
    static let browseButtonIdentifier = "browseButton"
    static let openLabelIdentifier = "openLabel"
    static let expansionSummaryIdentifier = "expansionSummary"
    static let okButtonNewInstanceValue = "Launches a new instance"
}
