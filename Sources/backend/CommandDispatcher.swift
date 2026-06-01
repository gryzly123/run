import AppKit

enum DispatchError: LocalizedError {
    case notFound(String)
    case launchFailed(String, Error)

    var errorDescription: String? { "Command couldn't be executed." }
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
            NSWorkspace.shared.open(appURL)
            return
        }

        if RunPath.isAbsolute(command), FileManager.default.fileExists(atPath: expanded) {
            let isDirectory = RunPath.isDirectory(expanded)
            if isDirectory ? settings.directoryModeEnabled : settings.fileModeEnabled {
                NSWorkspace.shared.open(URL(fileURLWithPath: expanded))
                return
            }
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
        let aliases = settings.aliases.filter(\.isValid)
        if let exact = aliases.first(where: { $0.alias == input }) {
            return exact.target
        }
        for alias in aliases {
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
