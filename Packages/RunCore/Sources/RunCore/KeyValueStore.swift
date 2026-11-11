import Foundation

/// Persistent key-value storage, abstracted so it can be replaced in tests.
/// `UserDefaults` conforms as-is.
public protocol KeyValueStore: AnyObject {
    func object(forKey key: String) -> Any?
    func set(_ value: Any?, forKey key: String)
    func removeObject(forKey key: String)
}

extension UserDefaults: KeyValueStore {}

/// `KeyValueStore` that keeps values in memory only.
public final class InMemoryKeyValueStore: KeyValueStore {
    public private(set) var values: [String: Any]

    public init(_ values: [String: Any] = [:]) {
        self.values = values
    }

    public func object(forKey key: String) -> Any? {
        values[key]
    }

    public func set(_ value: Any?, forKey key: String) {
        values[key] = value
    }

    public func removeObject(forKey key: String) {
        values[key] = nil
    }
}
