import Foundation
import Testing
import RunCore
@testable import Run

@Suite struct CommandExecutorTests {
    private let calculator = URL(fileURLWithPath: "/System/Applications/Calculator.app")
    private let textEdit = URL(fileURLWithPath: "/System/Applications/TextEdit.app")
    private let notes = URL(fileURLWithPath: "/Users/test/notes.txt")
    private let website = URL(string: "https://example.com")!

    private func requests(for command: ResolvedCommand, launchingNewAppInstance: Bool) -> [OpenRequest] {
        var recorded: [OpenRequest] = []
        CommandExecutor(opener: RecordingCommandOpener { recorded.append($0) })
            .execute(command, launchingNewAppInstance: launchingNewAppInstance)
        return recorded
    }

    // MARK: Apps

    @Test func appOpensNormallyByDefault() {
        #expect(requests(for: .app(calculator), launchingNewAppInstance: false) == [.open(calculator)])
    }

    @Test func appLaunchesNewInstanceWhenRequested() {
        #expect(requests(for: .app(calculator), launchingNewAppInstance: true) == [.openNewInstance(ofApplicationAt: calculator)])
    }

    // MARK: Files opened with a chosen app

    @Test func fileWithChosenAppReusesRunningInstanceByDefault() {
        #expect(
            requests(for: .path(notes, openWith: textEdit), launchingNewAppInstance: false)
                == [.openFile(notes, withApplicationAt: textEdit, inNewInstance: false)]
        )
    }

    @Test func fileWithChosenAppOpensInNewInstanceWhenRequested() {
        #expect(
            requests(for: .path(notes, openWith: textEdit), launchingNewAppInstance: true)
                == [.openFile(notes, withApplicationAt: textEdit, inNewInstance: true)]
        )
    }

    // MARK: Commands that ignore the new-instance request

    @Test func plainPathIgnoresNewInstanceRequest() {
        #expect(requests(for: .path(notes, openWith: nil), launchingNewAppInstance: true) == [.open(notes)])
    }

    @Test func webURLIgnoresNewInstanceRequest() {
        #expect(requests(for: .web(website), launchingNewAppInstance: true) == [.open(website)])
    }
}

@Suite struct CommandDispatcherTests {
    private struct SingleAppLocator: AppLocator {
        let appName: String
        let appURL: URL

        func findApp(named name: String) -> URL? {
            name.caseInsensitiveCompare(appName) == .orderedSame ? appURL : nil
        }
    }

    private let calculator = URL(fileURLWithPath: "/System/Applications/Calculator.app")

    private func requests(forInput input: String, launchingNewAppInstance: Bool) throws -> [OpenRequest] {
        var recorded: [OpenRequest] = []
        let resolver = CommandResolver(
            options: CommandResolver.Options(),
            apps: SingleAppLocator(appName: "Calculator.app", appURL: calculator),
            fileSystem: LocalFileSystem()
        )
        try CommandDispatcher(
            resolver: resolver,
            executor: CommandExecutor(opener: RecordingCommandOpener { recorded.append($0) })
        ).run(input, launchingNewAppInstance: launchingNewAppInstance)
        return recorded
    }

    @Test func typedAppNameLaunchesNewInstanceWhenRequested() throws {
        #expect(
            try requests(forInput: "Calculator.app", launchingNewAppInstance: true)
                == [.openNewInstance(ofApplicationAt: calculator)]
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
