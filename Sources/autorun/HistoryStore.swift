import Foundation
import Observation

@Observable
final class HistoryStore {
    static let shared = HistoryStore()

    let maxEntries = 30

    private let defaultsKey = "commandHistory"

    private(set) var entries: [String] = []

    private init() {
        entries = UserDefaults.standard.stringArray(forKey: defaultsKey) ?? []
    }

    func add(_ command: String) {
        let trimmed = command.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        entries.removeAll { $0 == trimmed }
        entries.insert(trimmed, at: 0)

        if entries.count > maxEntries {
            entries = Array(entries.prefix(maxEntries))
        }

        UserDefaults.standard.set(entries, forKey: defaultsKey)
    }
}
