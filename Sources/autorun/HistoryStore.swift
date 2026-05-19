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

        let limit = AppSettings.shared.historyLimit

        entries.removeAll { $0 == trimmed }

        if limit == 0 {
            entries = []
        } else {
            entries.insert(trimmed, at: 0)
            if entries.count > limit {
                entries = Array(entries.prefix(limit))
            }
        }

        UserDefaults.standard.set(entries, forKey: defaultsKey)
    }

    func trim(to limit: Int) {
        guard limit == 0 || entries.count > limit else { return }
        entries = limit == 0 ? [] : Array(entries.prefix(limit))
        UserDefaults.standard.set(entries, forKey: defaultsKey)
    }
}
