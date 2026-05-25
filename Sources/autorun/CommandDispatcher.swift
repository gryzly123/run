import AppKit

enum DispatchError: Error {
    case notFound(String)
    case launchFailed(String, Error)
}

struct CommandDispatcher {
    private static let appSearchPaths: [String] = [
        "/Applications",
        "/Applications/Utilities",
        "/System/Applications",
        "/System/Applications/Utilities",
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path,
    ]

    static func run(_ input: String) throws {
        let settings = AppSettings.shared
        let command = resolveAlias(input, using: settings)

        let expanded = command.expandingTildeInPath

        if settings.appModeEnabled, let appURL = findApp(named: command) {
            let config = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.openApplication(at: appURL, configuration: config)
            return
        }

        if settings.fileModeEnabled, isAbsolutePath(command), FileManager.default.fileExists(atPath: expanded), !isDirectory(expanded) {
            NSWorkspace.shared.open(URL(fileURLWithPath: expanded))
            return
        }

        if settings.directoryModeEnabled, isAbsolutePath(command), isDirectory(expanded) {
            NSWorkspace.shared.open(URL(fileURLWithPath: expanded))
            return
        }

        if settings.urlModeEnabled, let url = webURL(from: command) {
            NSWorkspace.shared.open(url)
            return
        }

        guard settings.shellModeEnabled else {
            throw DispatchError.notFound(command)
        }

        try runInShell(command)
    }

    private static func resolveAlias(_ input: String, using settings: AppSettings) -> String {
        if let exact = settings.aliases.first(where: { $0.alias == input }) {
            return exact.target
        }
        for alias in settings.aliases {
            if let resolved = regexResolve(input: input, pattern: alias.alias, target: alias.target) {
                return resolved
            }
        }
        return input
    }

    private static func regexResolve(input: String, pattern: String, target: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let fullRange = NSRange(input.startIndex..., in: input)
        guard let match = regex.firstMatch(in: input, range: fullRange),
              NSEqualRanges(match.range, fullRange) else { return nil }

        var result = target
        for i in 1..<match.numberOfRanges {
            guard let captureRange = Range(match.range(at: i), in: input) else { continue }
            result = result.replacingOccurrences(of: "{\(i)}", with: String(input[captureRange]))
        }
        return result
    }

    private static func webURL(from input: String) -> URL? {
        if let url = URL(string: input), let scheme = url.scheme,
           ["http", "https", "ftp"].contains(scheme), url.host != nil {
            return url
        }

        let bareHostPattern = #"^[a-zA-Z0-9]([a-zA-Z0-9\-]*[a-zA-Z0-9])?(\.[a-zA-Z]{2,})+(:[0-9]+)?(/.*)?$"#
        if input.range(of: bareHostPattern, options: .regularExpression) != nil,
           !input.contains(" "),
           let url = URL(string: "https://\(input)") {
            return url
        }

        return nil
    }

    private static func isAbsolutePath(_ path: String) -> Bool {
        path.hasPrefix("/") || path.hasPrefix("~")
    }

    private static func isDirectory(_ path: String) -> Bool {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir) else { return false }
        return isDir.boolValue
    }

    private static func findApp(named name: String) -> URL? {
        let normalized = name
            .replacingOccurrences(of: ".app", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: " ", with: "")
            .lowercased()

        for searchPath in appSearchPaths {
            guard let contents = try? FileManager.default.contentsOfDirectory(atPath: searchPath) else { continue }
            for item in contents {
                guard item.hasSuffix(".app") else { continue }
                let itemName = item
                    .replacingOccurrences(of: ".app", with: "")
                    .replacingOccurrences(of: " ", with: "")
                    .lowercased()
                if itemName == normalized {
                    return URL(fileURLWithPath: "\(searchPath)/\(item)")
                }
            }
        }

        return nil
    }

    private static func runInShell(_ command: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-c", command]
        do {
            try process.run()
        } catch {
            throw DispatchError.launchFailed(command, error)
        }
    }
}

private extension String {
    var expandingTildeInPath: String { (self as NSString).expandingTildeInPath }
}
