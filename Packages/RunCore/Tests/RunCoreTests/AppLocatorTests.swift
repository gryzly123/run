import Foundation
import Testing
@testable import RunCore

@Suite struct AppLocatorTests {
    var locator: DirectoryAppLocator { locator(matching: .original) }

    func locator(matching nameMatching: AppNameMatching) -> DirectoryAppLocator {
        DirectoryAppLocator(
            searchPaths: ["/Applications", "/System/Applications", "/Missing"],
            fileSystem: fileSystem,
            nameMatching: nameMatching,
            localizer: FakeAppNameLocalizer(names: [
                "/System/Applications/Maps.app": "Mapy",
                "/System/Applications/Calculator.app": "Kalkulator",
                "/Applications/Utilities/Terminal.app": "Terminal",
            ])
        )
    }

    let fileSystem = FakeFileSystem([
            "/Applications/",
            "/Applications/App Store.app/",
            "/Applications/Readme.txt",
            "/Applications/Shouting.APP/",
            "/Applications/My.application.app/",
            "/Applications/App Store.app/Contents/",
            "/Applications/App Store.app/Contents/Helper.app/",
            "/Applications/Utilities/",
            "/Applications/Utilities/Terminal.app/",
            "/Applications/Utilities/Calculator.app/",
            "/Applications/Vendor/",
            "/Applications/Vendor/Suite/",
            "/Applications/Vendor/Suite/Deep Tool.app/",
            "/Applications/Vendor/Suite/Terminal.app/",
            "/Applications/.hidden/",
            "/Applications/.hidden/Secret.app/",
            "/Applications/.Dotted.app/",
            "/System/Applications/",
            "/System/Applications/Calculator.app/",
            "/System/Applications/Maps.app/",
            "/System/Applications/App Store.app/",
        ])

    @Test(arguments: ["appstore", "App Store", "APPSTORE.app", "app store.APP"])
    func findsAppIgnoringCaseSpacesAndExtension(name: String) {
        #expect(locator.findApp(named: name) == URL(fileURLWithPath: "/Applications/App Store.app"))
    }

    @Test func searchesLaterDirectories() {
        #expect(locator.findApp(named: "maps") == URL(fileURLWithPath: "/System/Applications/Maps.app"))
    }

    @Test func findsAppInSubdirectory() {
        #expect(locator.findApp(named: "terminal") == URL(fileURLWithPath: "/Applications/Utilities/Terminal.app"))
    }

    @Test func findsAppInDeeplyNestedSubdirectory() {
        #expect(locator.findApp(named: "deeptool") == URL(fileURLWithPath: "/Applications/Vendor/Suite/Deep Tool.app"))
    }

    @Test func prefersNestedAppInEarlierSearchPathOverLaterSearchPath() {
        #expect(locator.findApp(named: "calculator") == URL(fileURLWithPath: "/Applications/Utilities/Calculator.app"))
    }

    @Test func doesNotSearchInsideAppBundles() {
        #expect(locator.findApp(named: "helper") == nil)
    }

    @Test func doesNotSearchInsideHiddenDirectories() {
        #expect(locator.findApp(named: "secret") == nil)
    }

    @Test func findsHiddenAppBundles() {
        #expect(locator.findApp(named: ".dotted") == URL(fileURLWithPath: "/Applications/.Dotted.app"))
    }

    @Test func ignoresNonAppItems() {
        #expect(locator.findApp(named: "readme.txt") == nil)
        #expect(locator.findApp(named: "readme") == nil)
    }

    @Test func findsBundlesWithUppercaseExtension() {
        #expect(locator.findApp(named: "shouting") == URL(fileURLWithPath: "/Applications/Shouting.APP"))
    }

    @Test func stripsOnlyTrailingAppExtension() {
        #expect(locator.findApp(named: "my.application") == URL(fileURLWithPath: "/Applications/My.application.app"))
        #expect(locator.findApp(named: "mylication") == nil)
    }

    @Test func returnsNilWhenNotFound() {
        #expect(locator.findApp(named: "nope") == nil)
    }

    // MARK: Localized names

    @Test func originalMatchingIgnoresLocalizedNames() {
        #expect(locator(matching: .original).findApp(named: "mapy") == nil)
    }

    @Test(arguments: ["mapy", "Mapy.app", "MAPY"])
    func localizedMatchingFindsAppByLocalizedName(name: String) {
        #expect(locator(matching: .localized).findApp(named: name) == URL(fileURLWithPath: "/System/Applications/Maps.app"))
    }

    @Test func localizedMatchingNoLongerFindsTranslatedAppByFileName() {
        #expect(locator(matching: .localized).findApp(named: "maps") == nil)
    }

    @Test func localizedMatchingFindsUntranslatedAppByFileName() {
        #expect(locator(matching: .localized).findApp(named: "appstore") == URL(fileURLWithPath: "/Applications/App Store.app"))
    }

    @Test(arguments: ["maps", "mapy"])
    func bothMatchingFindsAppByEitherName(name: String) {
        #expect(locator(matching: .both).findApp(named: name) == URL(fileURLWithPath: "/System/Applications/Maps.app"))
    }

    @Test func localizedNameOfUnlocalizedNestedAppDoesNotShadowShallowerMatch() {
        // Calculator.app in /Applications/Utilities has no translation, so "kalkulator" reaches the one in /System/Applications.
        #expect(locator(matching: .both).findApp(named: "kalkulator") == URL(fileURLWithPath: "/System/Applications/Calculator.app"))
        #expect(locator(matching: .both).findApp(named: "calculator") == URL(fileURLWithPath: "/Applications/Utilities/Calculator.app"))
    }

    // MARK: Index

    @Test func indexFindsWhatTheLocatorFinds() {
        let index = locator(matching: .both).buildIndex()
        for name in ["appstore", "maps", "mapy", "terminal", "deeptool", "kalkulator", "calculator", "nosuchapp"] {
            #expect(index.findApp(named: name) == locator(matching: .both).findApp(named: name), "\(name)")
        }
    }

    @Test func indexDoesNotReadTheDiskAgain() {
        var locator = locator
        let index = locator.buildIndex()
        locator = DirectoryAppLocator(searchPaths: [], fileSystem: FakeFileSystem())
        #expect(locator.findApp(named: "maps") == nil)
        #expect(index.findApp(named: "maps") == URL(fileURLWithPath: "/System/Applications/Maps.app"))
    }
}
