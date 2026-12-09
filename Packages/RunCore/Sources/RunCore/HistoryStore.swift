import Foundation
import Observation

/// Previously run commands, most recent first, persisted in a `KeyValueStore`.
@Observable
public final class HistoryStore {
    static let storedEntries = Setting("commandHistory", default: [String]())

    @ObservationIgnored private let store: KeyValueStore
    @ObservationIgnored private let fileSystem: FileSystem

    public private(set) var newestFirstEntries: [String]

    public var maxEntryCount: Int {
        didSet { dropEntriesOverMaxCount() }
    }

    public init(store: KeyValueStore, fileSystem: FileSystem = LocalFileSystem(), maxEntryCount: Int) {
        self.store = store
        self.fileSystem = fileSystem
        self.maxEntryCount = maxEntryCount
        self.newestFirstEntries = store.value(for: Self.storedEntries)
    }

    public func add(_ command: String) {
        let trimmed = command.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let entry = addingTrailingSlashIfDirectory(trimmed)

        newestFirstEntries.removeAll { Self.deduplicationKey($0) == Self.deduplicationKey(entry) }
        newestFirstEntries.insert(entry, at: 0)
        newestFirstEntries = Array(newestFirstEntries.prefix(maxEntryCount))

        save()
    }

    public func remove(_ command: String) {
        newestFirstEntries.removeAll { $0 == command }
        save()
    }

    public func removeAll() {
        newestFirstEntries.removeAll()
        save()
    }

    @discardableResult
    public func removeAll(where shouldRemove: (String) -> Bool) -> Int {
        let entryCountBeforeRemoval = newestFirstEntries.count
        newestFirstEntries.removeAll(where: shouldRemove)
        let removedEntryCount = entryCountBeforeRemoval - newestFirstEntries.count
        if removedEntryCount > 0 { save() }
        return removedEntryCount
    }

    private func dropEntriesOverMaxCount() {
        guard newestFirstEntries.count > maxEntryCount else { return }
        newestFirstEntries = Array(newestFirstEntries.prefix(maxEntryCount))
        save()
    }

    private func save() {
        store.set(newestFirstEntries, for: Self.storedEntries)
    }

    private func addingTrailingSlashIfDirectory(_ command: String) -> String {
        guard RunPath.isAbsoluteOrHomePath(command),
              !command.hasSuffix("/"),
              fileSystem.isDirectory(atPath: fileSystem.expandingTilde(in: command)) else {
            return command
        }
        return "\(command)/"
    }

    static func deduplicationKey(_ command: String) -> String {
        var key = command
        while key.count > 1, key.hasSuffix("/") {
            key.removeLast()
        }
        return key.lowercased()
    }
}
