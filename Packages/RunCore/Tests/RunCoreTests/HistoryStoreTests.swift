import Foundation
import Testing
@testable import RunCore

@Suite struct HistoryStoreTests {
    let fileSystem = FakeFileSystem([
        "/Users/test/",
        "/Users/test/Documents/",
        "/Users/test/notes.txt",
    ])

    func makeHistory(_ stored: [String] = [], maxEntryCount: Int = 30, store: InMemoryKeyValueStore? = nil) -> (HistoryStore, InMemoryKeyValueStore) {
        let store = store ?? InMemoryKeyValueStore([HistoryStore.storageKey: stored])
        return (HistoryStore(store: store, fileSystem: fileSystem, maxEntryCount: maxEntryCount), store)
    }

    func stored(_ store: InMemoryKeyValueStore) -> [String]? {
        store.values[HistoryStore.storageKey] as? [String]
    }

    // MARK: Loading and saving

    @Test func loadsStoredEntries() {
        let (history, _) = makeHistory(["b", "a"])
        #expect(history.newestFirstEntries == ["b", "a"])
    }

    @Test func startsEmptyWithoutStoredEntries() {
        let (history, _) = makeHistory(store: InMemoryKeyValueStore())
        #expect(history.newestFirstEntries.isEmpty)
    }

    @Test func persistsAfterAdd() {
        let (history, store) = makeHistory()
        history.add("safari")
        #expect(stored(store) == ["safari"])

        let reloaded = HistoryStore(store: store, fileSystem: fileSystem, maxEntryCount: 30)
        #expect(reloaded.newestFirstEntries == ["safari"])
    }

    // MARK: Adding

    @Test func addsNewestFirst() {
        let (history, _) = makeHistory()
        history.add("a")
        history.add("b")
        #expect(history.newestFirstEntries == ["b", "a"])
    }

    @Test func trimsWhitespaceAndIgnoresBlankInput() {
        let (history, store) = makeHistory()
        history.add("  safari  ")
        history.add("   ")
        #expect(history.newestFirstEntries == ["safari"])
        #expect(stored(store) == ["safari"])
    }

    @Test func readdingMovesEntryToTopIgnoringCase() {
        let (history, _) = makeHistory(["github.com", "Safari"])
        history.add("safari")
        #expect(history.newestFirstEntries == ["safari", "github.com"])
    }

    @Test func directoriesGetTrailingSlash() {
        let (history, _) = makeHistory()
        history.add("~/Documents")
        history.add("/Users/test/notes.txt")
        #expect(history.newestFirstEntries == ["/Users/test/notes.txt", "~/Documents/"])
    }

    @Test func directoryWithAndWithoutSlashIsOneEntry() {
        let (history, _) = makeHistory(["x", "~/Documents/"])
        history.add("~/Documents")
        #expect(history.newestFirstEntries == ["~/Documents/", "x"])
    }

    @Test func rootPathIsKeptDistinctFromEmpty() {
        #expect(HistoryStore.deduplicationKey("/") == "/")
        #expect(HistoryStore.deduplicationKey("~/A//") == "~/a")
    }

    // MARK: Max entry count

    @Test func addDropsOldestOverMaxEntryCount() {
        let (history, _) = makeHistory(["c", "b", "a"], maxEntryCount: 3)
        history.add("d")
        #expect(history.newestFirstEntries == ["d", "c", "b"])
    }

    @Test func zeroMaxEntryCountKeepsNothing() {
        let (history, store) = makeHistory(maxEntryCount: 0)
        history.add("safari")
        #expect(history.newestFirstEntries.isEmpty)
        #expect(stored(store) == [])
    }

    @Test func loweringMaxEntryCountDropsOldestImmediately() {
        let (history, store) = makeHistory(["c", "b", "a"])
        history.maxEntryCount = 2
        #expect(history.newestFirstEntries == ["c", "b"])
        #expect(stored(store) == ["c", "b"])
    }

    @Test func raisingMaxEntryCountDoesNotWrite() {
        let store = InMemoryKeyValueStore()
        let (history, _) = makeHistory(store: store)
        history.maxEntryCount = 100
        #expect(stored(store) == nil)
    }

    // MARK: Removing

    @Test func removesExactEntry() {
        let (history, store) = makeHistory(["b", "a"])
        history.remove("a")
        #expect(history.newestFirstEntries == ["b"])
        #expect(stored(store) == ["b"])
    }

    @Test func removeMatchesExactStringUnlikeAddsCaseInsensitiveDeduplication() {
        let (history, _) = makeHistory(["Safari"])
        history.remove("safari")
        #expect(history.newestFirstEntries == ["Safari"])
    }
}

@Suite struct KeyValueStoreTests {
    enum Mode: String { case a, b }

    @Test func typedValuesFallBackToDefault() {
        let store = InMemoryKeyValueStore(["int": 5, "string": "x", "mode": "b", "badMode": "zzz"])
        #expect(store.value(forKey: "int", default: 1) == 5)
        #expect(store.value(forKey: "missing", default: 1) == 1)
        #expect(store.value(forKey: "string", default: 1) == 1)
        #expect(store.value(forKey: "mode", default: Mode.a) == .b)
        #expect(store.value(forKey: "badMode", default: Mode.a) == .a)
    }

    @Test func decodesJSONOrFallsBack() throws {
        let data = try JSONEncoder().encode(["x", "y"])
        let store = InMemoryKeyValueStore(["list": data, "junk": Data("nope".utf8)])
        #expect(store.decoded([String].self, forKey: "list", default: []) == ["x", "y"])
        #expect(store.decoded([String].self, forKey: "junk", default: ["d"]) == ["d"])
    }

    @Test func userDefaultsNumbersBridgeToSwiftTypes() throws {
        let suite = "RunCoreTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let store: KeyValueStore = defaults
        store.set(588.0, forKey: "width")
        store.set(true, forKey: "flag")
        #expect(store.value(forKey: "width", default: CGFloat(420)) == 588)
        #expect(store.value(forKey: "flag", default: false) == true)
    }
}
