import Foundation

/// One thing the app asks the system to open.
public enum OpenRequest: Equatable, CustomStringConvertible {
    case open(URL)
    case openNewInstance(ofApplicationAt: URL)
    case openFile(URL, withApplicationAt: URL, inNewInstance: Bool)

    public var description: String {
        switch self {
        case .open(let url):
            "open \(url.absoluteString)"
        case .openNewInstance(let appURL):
            "openNewInstance \(appURL.absoluteString)"
        case .openFile(let url, let appURL, let inNewInstance):
            "openWith \(url.absoluteString) \(appURL.absoluteString) newInstance=\(inNewInstance)"
        }
    }
}

/// Performs `OpenRequest`s; the app supplies the implementation that talks to the system.
public protocol CommandOpener {
    func perform(_ request: OpenRequest)
}

/// `CommandOpener` for test runs: opens nothing and hands each request to `record`.
public struct RecordingCommandOpener: CommandOpener {
    private let record: (OpenRequest) -> Void

    public init(record: @escaping (OpenRequest) -> Void) {
        self.record = record
    }

    public func perform(_ request: OpenRequest) {
        record(request)
    }
}

/// Decides how a `ResolvedCommand` should be opened and hands that to a `CommandOpener`.
public struct CommandExecutor {
    private let opener: CommandOpener

    public init(opener: CommandOpener) {
        self.opener = opener
    }

    public func execute(_ command: ResolvedCommand, launchingNewAppInstance: Bool = false) {
        switch command {
        case .app(let appURL) where launchingNewAppInstance:
            opener.perform(.openNewInstance(ofApplicationAt: appURL))
        case .app(let url), .web(let url), .path(let url, openWith: nil):
            opener.perform(.open(url))
        case .path(let url, openWith: let appURL?):
            opener.perform(.openFile(url, withApplicationAt: appURL, inNewInstance: launchingNewAppInstance))
        }
    }
}

/// Resolves input and carries out the result.
public struct CommandDispatcher {
    private let resolver: CommandResolver
    private let executor: CommandExecutor

    public init(resolver: CommandResolver, executor: CommandExecutor) {
        self.resolver = resolver
        self.executor = executor
    }

    public func run(_ input: String, launchingNewAppInstance: Bool = false) throws {
        executor.execute(try resolver.resolve(input), launchingNewAppInstance: launchingNewAppInstance)
    }
}
