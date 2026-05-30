import Foundation
import Observation

@Observable
final class HistoryStore {
    static let shared = HistoryStore()

    private let defaultsKey = "commandHistory"

    private(set) var entries: [String] = []

    private init() {
        entries = UserDefaults.standard.stringArray(forKey: defaultsKey) ?? []
    }

    func add(_ command: String) {
        let trimmed = command.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let normalized = normalizedForHistory(trimmed)

        let limit = AppSettings.shared.historyLimit

        entries.removeAll { normalizedSuggestionKey($0) == normalizedSuggestionKey(normalized) }

        if limit == 0 {
            entries = []
        } else {
            entries.insert(normalized, at: 0)
            if entries.count > limit {
                entries = Array(entries.prefix(limit))
            }
        }

        UserDefaults.standard.set(entries, forKey: defaultsKey)
    }

    func remove(_ command: String) {
        entries.removeAll { $0 == command }
        UserDefaults.standard.set(entries, forKey: defaultsKey)
    }

    func trim(to limit: Int) {
        guard limit == 0 || entries.count > limit else { return }
        entries = limit == 0 ? [] : Array(entries.prefix(limit))
        UserDefaults.standard.set(entries, forKey: defaultsKey)
    }

    // When saving to command history, normalize directory paths by always adding a trailing slash
    private func normalizedForHistory(_ command: String) -> String {
        guard isPathLike(command), isDirectory(command), !command.hasSuffix("/") else {
            return command
        }

        return "\(command)/"
    }

    private func isPathLike(_ command: String) -> Bool {
        command.hasPrefix("/") || command == "~" || command.hasPrefix("~/")
    }

    private func isDirectory(_ command: String) -> Bool {
        var isDir: ObjCBool = false
        let path = (command as NSString).expandingTildeInPath
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir) else { return false }
        return isDir.boolValue
    }

    private func normalizedSuggestionKey(_ command: String) -> String {
        var normalized = command
        while normalized.count > 1, normalized.hasSuffix("/") {
            normalized.removeLast()
        }
        return normalized.lowercased()
    }
}
