import Foundation

/// Which names an app can be launched by.
public enum AppNameMatching: String, CaseIterable, Codable, Sendable {
    /// The bundle's file name (`Notes.app`).
    case original
    /// The name Finder shows in the system language (`Notatki.app`), or the file name for apps without one.
    case localized
    /// Either of the above.
    case both
}

/// Supplies the translated name Finder shows for an app bundle.
public protocol AppNameLocalizer {
    /// The app's name in the system language, or `nil` when Finder shows the file name.
    func localizedName(ofAppAt path: String) -> String?
}

/// Reads translated names straight from app bundles: `InfoPlist.loctable` (most Apple apps)
/// or `<language>.lproj/InfoPlist.strings`. Launch Services isn't used because it answers in the
/// language of the calling process, which here follows Run's own language setting rather than the system's.
/// Results are cached for the lifetime of the process.
public final class BundleAppNameLocalizer: AppNameLocalizer, @unchecked Sendable {
    public static let shared = BundleAppNameLocalizer()

    private let preferredLanguages: () -> [String]
    private let fileSystem: FileSystem
    private let lock = NSLock()
    private var cache: [String: String?] = [:]

    /// `preferredLanguages` defaults to the system-wide language list (what Finder uses), not this app's.
    public init(
        preferredLanguages: @escaping () -> [String] = BundleAppNameLocalizer.systemPreferredLanguages,
        fileSystem: FileSystem = LocalFileSystem()
    ) {
        self.preferredLanguages = preferredLanguages
        self.fileSystem = fileSystem
    }

    public static func systemPreferredLanguages() -> [String] {
        let global = CFPreferencesCopyValue(
            "AppleLanguages" as CFString,
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        ) as? [String]
        return global ?? Locale.preferredLanguages
    }

    public func localizedName(ofAppAt path: String) -> String? {
        lock.lock()
        if let cached = cache[path] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let name = readLocalizedName(ofAppAt: path)

        lock.lock()
        cache[path] = name
        lock.unlock()
        return name
    }

    private func readLocalizedName(ofAppAt path: String) -> String? {
        let bundleURL = URL(fileURLWithPath: path)
        let contents = bundleURL.appendingPathComponent("Contents")
        guard let info = NSDictionary(contentsOf: contents.appendingPathComponent("Info.plist")) as? [String: Any],
              let baseName = Self.bundleName(in: info) else {
            return nil
        }

        // Finder only translates apps that still carry their own name; a renamed bundle shows its file name.
        let fileStem = bundleURL.deletingPathExtension().lastPathComponent
        guard fileStem.caseInsensitiveCompare(baseName) == .orderedSame else { return nil }

        let tables = localizedInfoTables(in: contents.appendingPathComponent("Resources"))
        guard let language = Self.bestLanguage(among: Array(tables.keys), preferences: preferredLanguages()),
              let localized = tables[language].flatMap(Self.bundleName(in:)),
              localized != baseName else {
            return nil
        }
        return localized
    }

    private static func bundleName(in table: [String: Any]) -> String? {
        for key in ["CFBundleDisplayName", "CFBundleName"] {
            if let name = (table[key] as? String)?.trimmingCharacters(in: .whitespaces), !name.isEmpty {
                return name
            }
        }
        return nil
    }

    /// Language code → localized Info.plist keys.
    private func localizedInfoTables(in resources: URL) -> [String: [String: Any]] {
        var tables: [String: [String: Any]] = [:]

        if let loctable = NSDictionary(contentsOf: resources.appendingPathComponent("InfoPlist.loctable")) as? [String: Any] {
            for case let (language, table as [String: Any]) in loctable where table["CFBundleName"] != nil || table["CFBundleDisplayName"] != nil {
                tables[language] = table
            }
        }

        let entries = fileSystem.contentsOfDirectory(atPath: resources.path, includingHidden: false) ?? []
        for entry in entries where entry.name.hasSuffix(".lproj") {
            let language = String(entry.name.dropLast(".lproj".count))
            guard tables[language] == nil,
                  let strings = NSDictionary(contentsOf: resources.appendingPathComponent(entry.name).appendingPathComponent("InfoPlist.strings")) as? [String: Any]
            else { continue }
            tables[language] = strings
        }

        return tables
    }

    /// The best match among `available` for `preferences`, or `nil` when none shares a language with them.
    /// (`Bundle.preferredLocalizations` alone would fall back to an arbitrary language.)
    static func bestLanguage(among available: [String], preferences: [String]) -> String? {
        guard let best = Bundle.preferredLocalizations(from: available, forPreferences: preferences).first else { return nil }
        let preferredCodes = Set(preferences.compactMap(languageCode))
        guard let code = languageCode(best), preferredCodes.contains(code) else { return nil }
        return best
    }

    private static func languageCode(_ identifier: String) -> String? {
        Locale(identifier: identifier).language.languageCode?.identifier
    }
}
