import Foundation

/// A value persisted in a `KeyValueStore` under `key`, with the `defaultValue` used when nothing readable is stored.
/// The initializer picks the storage format: plain property-list values, `String` raw values for enums,
/// optionals that remove the key when set to `nil`, or JSON via `Setting.json`.
public struct Setting<Value> {
    public let key: String
    public let defaultValue: Value
    fileprivate let decode: (Any) -> Value?
    fileprivate let encode: (Value) -> Any?

    public init(_ key: String, default defaultValue: Value) {
        self.init(key: key, defaultValue: defaultValue, decode: { $0 as? Value }, encode: { $0 })
    }

    public init<Wrapped>(_ key: String) where Value == Wrapped? {
        self.init(key: key, defaultValue: nil, decode: { $0 as? Wrapped }, encode: { $0 })
    }

    private init(key: String, defaultValue: Value, decode: @escaping (Any) -> Value?, encode: @escaping (Value) -> Any?) {
        self.key = key
        self.defaultValue = defaultValue
        self.decode = decode
        self.encode = encode
    }
}

extension Setting where Value: RawRepresentable, Value.RawValue == String {
    public init(_ key: String, default defaultValue: Value) {
        self.init(
            key: key,
            defaultValue: defaultValue,
            decode: { ($0 as? String).flatMap(Value.init(rawValue:)) },
            encode: { $0.rawValue }
        )
    }
}

extension Setting where Value: Codable {
    public static func json(_ key: String, default defaultValue: Value) -> Setting {
        Setting(
            key: key,
            defaultValue: defaultValue,
            decode: { ($0 as? Data).flatMap { try? JSONDecoder().decode(Value.self, from: $0) } },
            encode: { try? JSONEncoder().encode($0) }
        )
    }
}

extension KeyValueStore {
    public func value<Value>(for setting: Setting<Value>) -> Value {
        object(forKey: setting.key).flatMap(setting.decode) ?? setting.defaultValue
    }

    public func set<Value>(_ value: Value, for setting: Setting<Value>) {
        if let encoded = setting.encode(value) {
            set(encoded, forKey: setting.key)
        } else {
            removeObject(forKey: setting.key)
        }
    }
}
