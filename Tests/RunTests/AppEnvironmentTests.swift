import Foundation
import RunCore
import Testing
@testable import Run

@Suite struct AppEnvironmentTests {
    private func requests(forInput input: String, launchingNewAppInstance: Bool) throws -> [OpenRequest] {
        var recorded: [OpenRequest] = []
        let environment = AppEnvironment.isolated(opener: RecordingCommandOpener { recorded.append($0) })
        try environment.run(input, launchingNewAppInstance: launchingNewAppInstance)
        return recorded
    }

    @Test func typedAppNameLaunchesNewInstanceWhenRequested() throws {
        #expect(
            try requests(forInput: "Calculator", launchingNewAppInstance: true)
                == [.openNewInstance(ofApplicationAt: URL(fileURLWithPath: "/System/Applications/Calculator.app"))]
        )
    }

    @Test func typedWebAddressIgnoresNewInstanceRequest() throws {
        #expect(
            try requests(forInput: "example.com", launchingNewAppInstance: true)
                == [.open(URL(string: "https://example.com")!)]
        )
    }

    @Test func unknownInputOpensNothing() {
        #expect(throws: CommandResolutionError.notFound("no such thing")) {
            try requests(forInput: "no such thing", launchingNewAppInstance: false)
        }
    }
}
