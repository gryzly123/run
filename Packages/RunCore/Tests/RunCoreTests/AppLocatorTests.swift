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

    @Test func returnsNilWhenNotFound() {
        #expect(locator.findApp(named: "nope") == nil)
    }
}
