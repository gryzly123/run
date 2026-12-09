import Foundation
import Testing
@testable import RunCore

@Suite struct CommandResolverTests {
    let calculator = URL(fileURLWithPath: "/System/Applications/Calculator.app")
    let textEdit = URL(fileURLWithPath: "/System/Applications/TextEdit.app")

    var fileSystem = FakeFileSystem([
        "/Users/test/",
        "/Users/test/notes.txt",
        "/Users/test/Documents/",
    ])

    func resolver(_ options: CommandResolver.Options = CommandResolver.Options()) -> CommandResolver {
        CommandResolver(
            options: options,
            apps: FakeAppLocator(apps: ["calculator": calculator, "textedit": textEdit]),
            fileSystem: fileSystem
        )
    }

    // MARK: Apps

    @Test func resolvesAppByName() throws {
        #expect(try resolver().resolve("calculator") == .app(calculator))
    }

    @Test func resolvesAppThroughAlias() throws {
        let options = CommandResolver.Options(aliases: [CommandAlias(alias: "calc", target: "Calculator.app")])
        #expect(try resolver(options).resolve("calc") == .app(calculator))
    }

    @Test func appModeDisabledSkipsApps() {
        #expect(throws: CommandResolutionError.notFound("calculator")) {
            try resolver(CommandResolver.Options(modes: LaunchModes.all.subtracting(.apps))).resolve("calculator")
        }
    }

    // MARK: Paths

    @Test func resolvesFileWithTilde() throws {
        #expect(try resolver().resolve("~/notes.txt") == .path(URL(fileURLWithPath: "/Users/test/notes.txt"), openWith: nil))
    }

    @Test func resolvesDirectory() throws {
        #expect(try resolver().resolve("/Users/test/Documents") == .path(URL(fileURLWithPath: "/Users/test/Documents"), openWith: nil))
    }

    @Test func missingPathIsNotFound() {
        #expect(throws: CommandResolutionError.notFound("/nope")) {
            try resolver().resolve("/nope")
        }
    }

    @Test func fileModeDisabledSkipsFilesButNotDirectories() throws {
        let r = resolver(CommandResolver.Options(modes: LaunchModes.all.subtracting(.files)))
        #expect(throws: CommandResolutionError.self) { try r.resolve("~/notes.txt") }
        #expect(try r.resolve("~/Documents") == .path(URL(fileURLWithPath: "/Users/test/Documents"), openWith: nil))
    }

    @Test func directoryModeDisabledSkipsDirectories() {
        #expect(throws: CommandResolutionError.self) {
            try resolver(CommandResolver.Options(modes: LaunchModes.all.subtracting(.directories))).resolve("~/Documents")
        }
    }

    @Test func relativePathIsNotOpenedAsFile() {
        #expect(throws: CommandResolutionError.self) {
            try resolver(CommandResolver.Options(modes: LaunchModes.all.subtracting(.urls))).resolve("notes.txt")
        }
    }

    @Test func bareFileNameWithTwoLetterOrLongerExtensionIsTreatedAsHostname() throws {
        #expect(try resolver().resolve("notes.txt") == .web(URL(string: "https://notes.txt")!))
    }

    // MARK: Open with app

    @Test func opensPathWithSpecifiedApp() throws {
        #expect(try resolver().resolve("~/notes.txt@TextEdit.app") ==
            .path(URL(fileURLWithPath: "/Users/test/notes.txt"), openWith: textEdit))
    }

    @Test func opensPathWithAppSpecifiedThroughAlias() throws {
        let options = CommandResolver.Options(aliases: [CommandAlias(alias: "edit", target: "TextEdit.app")])
        #expect(try resolver(options).resolve("~/notes.txt@edit") ==
            .path(URL(fileURLWithPath: "/Users/test/notes.txt"), openWith: textEdit))
    }

    @Test(arguments: ["TextEdit", "textedit", "text edit", "TEXTEDIT.APP"])
    func opensPathWithSpecifiedAppWithoutExtension(app: String) throws {
        #expect(try resolver().resolve("~/notes.txt@\(app)") ==
            .path(URL(fileURLWithPath: "/Users/test/notes.txt"), openWith: textEdit))
    }

    @Test func pathContainingAtSignStillOpensWhenNoSuchAppExists() throws {
        var fileSystem = fileSystem
        fileSystem.existingPaths.insert("/Users/test/me@work.txt")
        let resolver = CommandResolver(
            options: CommandResolver.Options(),
            apps: FakeAppLocator(apps: ["textedit": textEdit]),
            fileSystem: fileSystem
        )
        #expect(try resolver.resolve("~/me@work.txt") == .path(URL(fileURLWithPath: "/Users/test/me@work.txt"), openWith: nil))
    }

    @Test func unknownSpecifiedAppWithoutExtensionThrows() {
        #expect(throws: CommandResolutionError.openWithAppNotFound("Nope")) {
            try resolver().resolve("~/notes.txt@Nope")
        }
    }

    @Test func unknownSpecifiedAppThrows() {
        #expect(throws: CommandResolutionError.openWithAppNotFound("Nope.app")) {
            try resolver().resolve("~/notes.txt@Nope.app")
        }
    }

    @Test func openWithDisabledTreatsAtSignAsPartOfPath() {
        #expect(throws: CommandResolutionError.self) {
            try resolver(CommandResolver.Options(modes: LaunchModes.all.subtracting(.openWithSpecifiedApp))).resolve("~/notes.txt@TextEdit.app")
        }
    }

    @Test func openWithIsOffWhenAppModeIsOff() {
        #expect(throws: CommandResolutionError.self) {
            try resolver(CommandResolver.Options(modes: LaunchModes.all.subtracting(.apps))).resolve("~/notes.txt@TextEdit.app")
        }
    }

    @Test(arguments: [
        ("~/a@TextEdit.app", "~/a", "TextEdit.app"),
        ("~/a@b@Some App.APP", "~/a@b", "Some App.APP"),
        ("~/a@.app", "~/a@.app", nil),
        ("@TextEdit.app", "@TextEdit.app", nil),
        ("~/a@TextEdit", "~/a", "TextEdit"),
        ("~/a@photo booth", "~/a", "photo booth"),
        ("~/a@ ", "~/a@ ", nil),
        ("~/a@", "~/a@", nil),
        ("~/a", "~/a", nil),
    ] as [(String, String, String?)])
    func parsesOpenWithSuffix(input: String, path: String, app: String?) {
        #expect(CommandResolver.openWithSpecificAppRequest(from: input) == app.map { .init(path: path, applicationName: $0) })
    }

    // MARK: Expansion

    @Test(arguments: [
        ("calculator", CommandExpansion.app(name: "Calculator")),
        ("calc", .app(name: "Calculator")),
        ("  calc ", .app(name: "Calculator")),
        ("github.com", .page(URL(string: "https://github.com")!)),
        ("~/Documents", .path("~/Documents", isDirectory: true, openWithAppNamed: nil)),
        ("~", .path("~", isDirectory: true, openWithAppNamed: nil)),
        ("/Users/test/notes.txt", .path("~/notes.txt", isDirectory: false, openWithAppNamed: nil)),
        ("/Applications/Shared", .path("/Applications/Shared", isDirectory: true, openWithAppNamed: nil)),
        ("~/notes.txt@TextEdit.app", .path("~/notes.txt", isDirectory: false, openWithAppNamed: "TextEdit")),
        ("~/notes.txt@edit", .path("~/notes.txt", isDirectory: false, openWithAppNamed: "TextEdit")),
    ])
    func describesExpansion(input: String, expansion: CommandExpansion) {
        var fileSystem = fileSystem
        fileSystem.existingPaths.insert("/Applications/Shared/")
        let resolver = CommandResolver(
            options: CommandResolver.Options(aliases: [
                CommandAlias(alias: "calc", target: "Calculator.app"),
                CommandAlias(alias: "edit", target: "TextEdit.app"),
            ]),
            apps: FakeAppLocator(apps: ["calculator": calculator, "textedit": textEdit]),
            fileSystem: fileSystem
        )
        #expect(resolver.expansion(of: input) == expansion)
    }

    @Test(arguments: ["nothing like this", "/nope", "~/notes.txt@Nope.app", "calculatr.app"])
    func unresolvableInputExpandsToInvalid(input: String) {
        #expect(resolver().expansion(of: input) == .invalid)
    }

    @Test(arguments: ["", "   "])
    func emptyInputHasNoExpansion(input: String) {
        #expect(resolver().expansion(of: input) == nil)
    }

    // MARK: Web URLs

    @Test(arguments: [
        ("https://example.com", "https://example.com"),
        ("http://example.com/a?b=c", "http://example.com/a?b=c"),
        ("ftp://files.example.com", "ftp://files.example.com"),
        ("github.com", "https://github.com"),
        ("github.com/torvalds/linux", "https://github.com/torvalds/linux"),
        ("localhost.dev:8080/x", "https://localhost.dev:8080/x"),
        ("https://example.app", "https://example.app"),
        ("example.app/", "https://example.app/"),
        ("example.app/about", "https://example.app/about"),
        ("example.app:8080", "https://example.app:8080"),
        ("example.APP:8080/", "https://example.APP:8080/"),
        ("example.apple", "https://example.apple"),
    ])
    func detectsWebURLs(input: String, expected: String) {
        #expect(CommandResolver.webURL(from: input) == URL(string: expected))
    }

    @Test(arguments: ["calculator", "foo bar.com", "file:///etc", "mailto:a@b.com", "a.b", "-x.com", "example.app", "Example.APP", "some.example.app"])
    func rejectsNonWebInput(input: String) {
        #expect(CommandResolver.webURL(from: input) == nil)
    }

    @Test func urlModeDisabledSkipsUrls() {
        #expect(throws: CommandResolutionError.notFound("github.com")) {
            try resolver(CommandResolver.Options(modes: LaunchModes.all.subtracting(.urls))).resolve("github.com")
        }
    }

    @Test func appTakesPriorityOverUrl() throws {
        let r = CommandResolver(
            options: CommandResolver.Options(),
            apps: FakeAppLocator(apps: ["example.com": calculator]),
            fileSystem: fileSystem
        )
        #expect(try r.resolve("example.com") == .app(calculator))
    }
}

@Suite struct LaunchModesTests {
    @Test func pathsAreAllowedByTheirOwnMode() {
        let filesOnly: LaunchModes = [.files]
        #expect(filesOnly.allowsPath(isDirectory: false))
        #expect(!filesOnly.allowsPath(isDirectory: true))
        #expect(filesOnly.allowsPaths)
        #expect(!LaunchModes([.apps, .urls]).allowsPaths)
    }

    @Test func openingWithASpecifiedAppNeedsAppsAndPaths() {
        #expect(LaunchModes.all.allowsOpeningWithSpecifiedApp)
        #expect(!LaunchModes.all.subtracting(.apps).allowsOpeningWithSpecifiedApp)
        #expect(!LaunchModes.all.subtracting([.files, .directories]).allowsOpeningWithSpecifiedApp)
        #expect(!LaunchModes.all.subtracting(.openWithSpecifiedApp).allowsOpeningWithSpecifiedApp)
    }
}
