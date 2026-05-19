import AppKit
import Foundation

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
        NSString("~/Applications").expandingTildeInPath
    ]

    static func run(_ input: String) throws {
        let trimmed = input.trimmingCharacters(in: .whitespaces)
        let settings = AppSettings.shared

        if settings.urlModeEnabled, let url = webURL(from: trimmed) {
            NSWorkspace.shared.open(url)
            return
        }

        let expanded = NSString(string: trimmed).expandingTildeInPath

        if settings.directoryModeEnabled, isDirectory(expanded) {
            NSWorkspace.shared.open(URL(fileURLWithPath: expanded))
            return
        }

        if settings.fileModeEnabled {
            if FileManager.default.fileExists(atPath: expanded) {
                NSWorkspace.shared.open(URL(fileURLWithPath: expanded))
                return
            }

            if let appURL = findApp(named: trimmed) {
                let config = NSWorkspace.OpenConfiguration()
                NSWorkspace.shared.openApplication(at: appURL, configuration: config)
                return
            }
        }

        guard settings.shellModeEnabled else {
            throw DispatchError.notFound(trimmed)
        }

        try runInShell(trimmed)
    }

    private static func webURL(from input: String) -> URL? {
        if let url = URL(string: input), let scheme = url.scheme,
           ["http", "https", "ftp"].contains(scheme), url.host != nil {
            return url
        }

        let bareHostPattern = #"^[a-zA-Z0-9]([a-zA-Z0-9\-]*[a-zA-Z0-9])?(\.[a-zA-Z]{2,})+(:[0-9]+)?(/.*)?$"#
        if let _ = input.range(of: bareHostPattern, options: .regularExpression),
           !input.contains(" "),
           let url = URL(string: "https://\(input)") {
            return url
        }

        return nil
    }

    private static func isDirectory(_ path: String) -> Bool {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir) else { return false }
        return isDir.boolValue
    }

    private static func findApp(named name: String) -> URL? {
        let normalized = name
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
