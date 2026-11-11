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

extension KeyValueStore {
    public func value<T>(forKey key: String, default defaultValue: T) -> T {
        object(forKey: key) as? T ?? defaultValue
    }

    public func value<T: RawRepresentable>(forKey key: String, default defaultValue: T) -> T where T.RawValue == String {
        (object(forKey: key) as? String).flatMap(T.init(rawValue:)) ?? defaultValue
    }

    public func decoded<T: Decodable>(_ type: T.Type, forKey key: String, default defaultValue: T) -> T {
        guard let data = object(forKey: key) as? Data,
              let decoded = try? JSONDecoder().decode(type, from: data) else {
            return defaultValue
        }
        return decoded
    }
}
