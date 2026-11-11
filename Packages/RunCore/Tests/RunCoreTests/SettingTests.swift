import Foundation
import Testing
@testable import RunCore

@Suite struct SettingTests {
    enum Mode: String, Codable { case a, b }

    // MARK: Reading

    @Test func readsStoredValueOrFallsBackToDefault() {
        let count = Setting("count", default: 1)
        #expect(InMemoryKeyValueStore(["count": 5]).value(for: count) == 5)
        #expect(InMemoryKeyValueStore().value(for: count) == 1)
        #expect(InMemoryKeyValueStore(["count": "five"]).value(for: count) == 1)
    }

    @Test func enumsAreReadFromRawValueOrFallBackToDefault() {
        let mode = Setting("mode", default: Mode.a)
        #expect(InMemoryKeyValueStore(["mode": "b"]).value(for: mode) == .b)
        #expect(InMemoryKeyValueStore(["mode": "zzz"]).value(for: mode) == .a)
    }

    @Test func jsonIsDecodedOrFallsBackToDefault() throws {
        let list = Setting.json("list", default: ["default"])
        let data = try JSONEncoder().encode(["x", "y"])
        #expect(InMemoryKeyValueStore(["list": data]).value(for: list) == ["x", "y"])
        #expect(InMemoryKeyValueStore(["list": Data("nope".utf8)]).value(for: list) == ["default"])
    }

    @Test func optionalsDefaultToNil() {
        let icon = Setting<Data?>("icon")
        #expect(InMemoryKeyValueStore().value(for: icon) == nil)
        #expect(InMemoryKeyValueStore(["icon": Data([1])]).value(for: icon) == Data([1]))
    }

    // MARK: Writing

    @Test func writesValuesInTheirStorageFormat() {
        let store = InMemoryKeyValueStore()
        store.set(5, for: Setting("count", default: 1))
        store.set(.b, for: Setting("mode", default: Mode.a))
        #expect(store.values["count"] as? Int == 5)
        #expect(store.values["mode"] as? String == "b")
    }

    @Test func writtenValuesReadBack() {
        let store = InMemoryKeyValueStore()
        let list = Setting.json("list", default: [Mode.a])
        store.set([.b, .b], for: list)
        #expect(store.values["list"] is Data)
        #expect(store.value(for: list) == [.b, .b])
    }

    @Test func settingOptionalToNilRemovesTheKey() {
        let icon = Setting<Data?>("icon")
        let store = InMemoryKeyValueStore(["icon": Data([1])])
        store.set(nil, for: icon)
        #expect(store.values["icon"] == nil)
    }

    // MARK: UserDefaults

    @Test func userDefaultsNumbersBridgeToSwiftTypes() throws {
        let suite = "RunCoreTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let width = Setting("width", default: CGFloat(420))
        let flag = Setting("flag", default: false)
        defaults.set(588.0, for: Setting("width", default: 0.0))
        defaults.set(true, for: flag)
        #expect(defaults.value(for: width) == 588)
        #expect(defaults.value(for: flag) == true)
    }
}
