import Foundation

/// How this process was started: by the user, as the host of the unit tests, or driven by the UI tests.
enum LaunchMode {
    case normal
    case hostingUnitTests
    case uiTesting

    static let current = LaunchMode(processEnvironment: ProcessInfo.processInfo.environment)

    init(processEnvironment: [String: String]) {
        if processEnvironment[UITestingContract.launchLogPathEnvironmentKey] != nil {
            self = .uiTesting
        } else if processEnvironment["XCTestConfigurationFilePath"] != nil {
            self = .hostingUnitTests
        } else {
            self = .normal
        }
    }
}
