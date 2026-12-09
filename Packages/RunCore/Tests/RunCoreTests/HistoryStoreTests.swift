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
        let store = store ?? InMemoryKeyValueStore([HistoryStore.storedEntries.key: stored])
        return (HistoryStore(store: store, fileSystem: fileSystem, maxEntryCount: maxEntryCount), store)
    }

    func stored(_ store: InMemoryKeyValueStore) -> [String]? {
        store.values[HistoryStore.storedEntries.key] as? [String]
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

    @Test func removeAllEmptiesHistoryAndStorage() {
        let (history, store) = makeHistory(["b", "a"])
        history.removeAll()
        #expect(history.newestFirstEntries.isEmpty)
        #expect(stored(store) == [])
    }

    @Test func removeAllWhereDropsMatchingEntriesAndReportsHowMany() {
        let (history, store) = makeHistory(["c", "stale1", "b", "stale2", "a"])
        let removedEntryCount = history.removeAll { $0.hasPrefix("stale") }
        #expect(removedEntryCount == 2)
        #expect(history.newestFirstEntries == ["c", "b", "a"])
        #expect(stored(store) == ["c", "b", "a"])
    }

    @Test func removeAllWhereNothingMatchesDoesNotWrite() {
        let store = InMemoryKeyValueStore()
        let (history, _) = makeHistory(store: store)
        let removedEntryCount = history.removeAll { _ in false }
        #expect(removedEntryCount == 0)
        #expect(stored(store) == nil)
    }

    @Test func removeAllWhereUnresolvableKeepsOnlyCommandsThatStillResolve() {
        let (history, _) = makeHistory(["~/Documents/", "/Users/test/deleted.txt", "github.com", "uninstalled app"])
        let resolver = CommandResolver(options: .init(), apps: FakeAppLocator(), fileSystem: fileSystem)
        let removedEntryCount = history.removeAll(where: resolver.cannotResolve)
        #expect(removedEntryCount == 2)
        #expect(history.newestFirstEntries == ["~/Documents/", "github.com"])
    }
}
