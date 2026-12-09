import Foundation
import Testing
@testable import RunCore

@Suite struct AppNameLocalizerTests {
    let root: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("AppNameLocalizerTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    /// Writes `<root>/<fileName>` with an Info.plist naming it `bundleName`.
    @discardableResult
    func makeApp(_ fileName: String, bundleName: String, displayName: String? = nil) throws -> URL {
        let app = root.appendingPathComponent(fileName)
        let resources = app.appendingPathComponent("Contents/Resources")
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        var info: [String: Any] = ["CFBundleName": bundleName]
        if let displayName { info["CFBundleDisplayName"] = displayName }
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: app.appendingPathComponent("Contents/Info.plist"))
        return app
    }

    func writeLoctable(_ tables: [String: Any], in app: URL) throws {
        try PropertyListSerialization.data(fromPropertyList: tables, format: .binary, options: 0)
            .write(to: app.appendingPathComponent("Contents/Resources/InfoPlist.loctable"))
    }

    func writeStrings(_ text: String, language: String, in app: URL, encoding: String.Encoding = .utf16) throws {
        let lproj = app.appendingPathComponent("Contents/Resources/\(language).lproj")
        try FileManager.default.createDirectory(at: lproj, withIntermediateDirectories: true)
        try text.write(to: lproj.appendingPathComponent("InfoPlist.strings"), atomically: true, encoding: encoding)
    }

    func localizer(_ languages: [String]) -> BundleAppNameLocalizer {
        BundleAppNameLocalizer(preferredLanguages: { languages })
    }

    @Test func readsNameFromLoctable() throws {
        let app = try makeApp("Notes.app", bundleName: "Notes")
        try writeLoctable([
            "LocProvenance": ["pl": 1, "en": 1],
            "en": ["CFBundleDisplayName": "Notes", "CFBundleName": "Notes"],
            "pl": ["CFBundleDisplayName": "Notatki", "CFBundleName": "Notatki"],
        ], in: app)
        #expect(localizer(["pl-PL"]).localizedName(ofAppAt: app.path) == "Notatki")
    }

    @Test func readsNameFromUTF16StringsFile() throws {
        let app = try makeApp("Firefox.app", bundleName: "Firefox", displayName: "Firefox")
        try writeStrings(#"CFBundleDisplayName = "Lisek"; CFBundleName = "Lisek";"#, language: "pl", in: app)
        #expect(localizer(["pl-PL", "en-US"]).localizedName(ofAppAt: app.path) == "Lisek")
    }

    @Test func prefersDisplayNameOverBundleName() throws {
        let app = try makeApp("Notes.app", bundleName: "Notes")
        try writeStrings(#"CFBundleName = "Krótka"; CFBundleDisplayName = "Notatki";"#, language: "pl", in: app, encoding: .utf8)
        #expect(localizer(["pl"]).localizedName(ofAppAt: app.path) == "Notatki")
    }

    @Test func isNilWithoutTranslationForSystemLanguage() throws {
        let app = try makeApp("Notes.app", bundleName: "Notes")
        try writeLoctable(["de": ["CFBundleName": "Notizen"]], in: app)
        #expect(localizer(["pl-PL"]).localizedName(ofAppAt: app.path) == nil)
    }

    @Test func isNilWhenTranslationEqualsOriginal() throws {
        let app = try makeApp("Terminal.app", bundleName: "Terminal")
        try writeLoctable(["pl": ["CFBundleName": "Terminal"]], in: app)
        #expect(localizer(["pl"]).localizedName(ofAppAt: app.path) == nil)
    }

    @Test func isNilForRenamedBundle() throws {
        let app = try makeApp("My Notes.app", bundleName: "Notes")
        try writeLoctable(["pl": ["CFBundleName": "Notatki"]], in: app)
        #expect(localizer(["pl"]).localizedName(ofAppAt: app.path) == nil)
    }

    @Test func isNilForMissingBundle() {
        #expect(localizer(["pl"]).localizedName(ofAppAt: root.appendingPathComponent("Nope.app").path) == nil)
    }

    @Test(arguments: [
        (["de", "fr"], ["pl-PL"], nil),
        (["de", "en", "pl"], ["pl-PL"], "pl"),
        (["pt_BR", "pt_PT", "en"], ["pt-PT"], "pt_PT"),
        (["de", "en"], ["pl-PL", "en-GB"], "en"),
    ] as [([String], [String], String?)])
    func picksBestLanguageSharingACodeWithPreferences(available: [String], preferences: [String], expected: String?) {
        #expect(BundleAppNameLocalizer.bestLanguage(among: available, preferences: preferences) == expected)
    }
}
