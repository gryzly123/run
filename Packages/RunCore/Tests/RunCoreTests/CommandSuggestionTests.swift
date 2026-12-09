import Testing
@testable import RunCore

@Suite struct CommandSuggestionTests {
    let fileSystem = FakeFileSystem([
        "/Users/test/",
        "/Users/test/Documents/",
        "/Users/test/Downloads/",
        "/Users/test/.config/",
        "/Users/test/.zshrc",
        "/Users/test/dev.txt",
        "/Users/test/Desktop/",
        "/Users/test/Documents/report.pdf",
    ])

    func suggest(
        _ input: String,
        history: [String] = [],
        files: Bool = true,
        directories: Bool = true,
        hidden: HiddenFileSuggestionMode = .conditional
    ) -> [CommandSuggestion] {
        CommandSuggestion.suggestions(
            for: input,
            history: history,
            modes: LaunchModes.all.subtracting([files ? [] : .files, directories ? [] : .directories]),
            hiddenFileSuggestionMode: hidden,
            fileSystem: fileSystem
        )
    }

    func values(_ suggestions: [CommandSuggestion]) -> [String] { suggestions.map(\.value) }

    // MARK: Paths

    @Test func listsHomeForTilde() {
        #expect(values(suggest("~")) == ["~/Desktop", "~/Documents", "~/Downloads", "~/dev.txt"])
    }

    @Test func directoriesFirstThenCaseInsensitiveAlphabetical() {
        let result = suggest("~/d")
        #expect(values(result) == ["~/Desktop", "~/Documents", "~/Downloads", "~/dev.txt"])
        #expect(result.map(\.kind) == [.directory, .directory, .directory, .file])
    }

    @Test func filtersByPartialComponent() {
        #expect(values(suggest("~/Do")) == ["~/Documents", "~/Downloads"])
    }

    @Test func listsDirectoryContentsAfterTrailingSlash() {
        #expect(values(suggest("~/Documents/")) == ["~/Documents/report.pdf"])
    }

    @Test func absolutePathsKeepTheirPrefix() {
        #expect(values(suggest("/Users/test/Doc")) == ["/Users/test/Documents"])
    }

    @Test func hiddenConditionalShowsOnlyWhenTypingDot() {
        #expect(!values(suggest("~/")).contains("~/.zshrc"))
        #expect(values(suggest("~/.")) == ["~/.config", "~/.zshrc"])
    }

    @Test func hiddenAlwaysAndNever() {
        #expect(values(suggest("~/", hidden: .always)).contains("~/.zshrc"))
        #expect(values(suggest("~/.", hidden: .never)).isEmpty)
    }

    @Test func respectsFileAndDirectoryModes() {
        #expect(values(suggest("~/d", files: false)) == ["~/Desktop", "~/Documents", "~/Downloads"])
        #expect(values(suggest("~/d", directories: false)) == ["~/dev.txt"])
        #expect(suggest("~/d", files: false, directories: false).isEmpty)
    }

    @Test func nonPathInputHasNoPathSuggestions() {
        #expect(suggest("Documents").isEmpty)
        #expect(suggest("~x").isEmpty)
    }

    @Test func unreadableDirectoryHasNoSuggestions() {
        #expect(suggest("/nowhere/x").isEmpty)
    }

    // MARK: History

    @Test func emptyInputShowsAllHistory() {
        let result = suggest("", history: ["safari", "github.com"])
        #expect(values(result) == ["safari", "github.com"])
        #expect(result.allSatisfy { $0.kind == .history })
    }

    @Test func historyMatchesSubstringCaseInsensitively() {
        #expect(values(suggest("HUB", history: ["safari", "github.com"])) == ["github.com"])
    }

    @Test func pathSuggestionsComeBeforeHistory() {
        let result = suggest("~/Do", history: ["~/Documents/"])
        #expect(values(result) == ["~/Documents", "~/Downloads", "~/Documents/"])
        #expect(result.last?.kind == .history)
    }

    // MARK: Path parts

    @Test(arguments: [
        ("~", "/Users/test", "~", ""),
        ("~/", "/Users/test/", "~/", ""),
        ("~/Doc", "/Users/test", "~", "Doc"),
        ("/Users", "/", "/", "Users"),
        ("/Users/test/a/b", "/Users/test/a", "/Users/test/a", "b"),
    ])
    func splitsPath(input: String, expanded: String, typed: String, partialName: String) {
        #expect(CommandSuggestion.pathParts(for: input, fileSystem: fileSystem) ==
            .init(expandedDirectory: expanded, typedDirectory: typed, partialName: partialName))
    }
}
