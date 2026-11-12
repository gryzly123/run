import Foundation
import Testing
@testable import RunCore

@Suite struct AppLocatorTests {
    let locator = DirectoryAppLocator(
        searchPaths: ["/Applications", "/System/Applications", "/Missing"],
        fileSystem: FakeFileSystem([
            "/Applications/",
            "/Applications/App Store.app/",
            "/Applications/Readme.txt",
            "/Applications/Shouting.APP/",
            "/Applications/My.application.app/",
            "/System/Applications/",
            "/System/Applications/Calculator.app/",
            "/System/Applications/App Store.app/",
        ])
    )

    @Test(arguments: ["appstore", "App Store", "APPSTORE.app", "app store.APP"])
    func findsAppIgnoringCaseSpacesAndExtension(name: String) {
        #expect(locator.findApp(named: name) == URL(fileURLWithPath: "/Applications/App Store.app"))
    }

    @Test func searchesLaterDirectories() {
        #expect(locator.findApp(named: "calculator") == URL(fileURLWithPath: "/System/Applications/Calculator.app"))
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
}
