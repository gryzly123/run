import Foundation
import Testing
@testable import RunCore

@Suite struct AliasResolverTests {
    @Test func returnsInputWhenNoAliasMatches() {
        #expect(AliasResolver.resolve("safari", aliases: [CommandAlias(alias: "calc", target: "Calculator.app")]) == "safari")
    }

    @Test func exactAliasMatches() {
        let aliases = [CommandAlias(alias: "calc", target: "Calculator.app")]
        #expect(AliasResolver.resolve("calc", aliases: aliases) == "Calculator.app")
    }

    @Test func exactAliasIsCaseSensitive() {
        let aliases = [CommandAlias(alias: "calc", target: "Calculator.app")]
        #expect(AliasResolver.resolve("Calc", aliases: aliases) == "Calc")
    }

    @Test func exactAliasWinsOverEarlierRegexAlias() {
        let aliases = [
            CommandAlias(isRegex: true, alias: "c.*", target: "regex"),
            CommandAlias(alias: "calc", target: "exact"),
        ]
        #expect(AliasResolver.resolve("calc", aliases: aliases) == "exact")
    }

    @Test func regexAliasSubstitutesCaptureGroups() {
        let aliases = [CommandAlias(isRegex: true, alias: "gh/(.+)", target: "https://github.com/{1}")]
        #expect(AliasResolver.resolve("gh/torvalds/linux", aliases: aliases) == "https://github.com/torvalds/linux")
    }

    @Test func regexAliasSubstitutesMultipleGroups() {
        let aliases = [CommandAlias(isRegex: true, alias: "([A-Z]+)-([0-9]+)", target: "jira.example.com/issue/{1}-{2}")]
        #expect(AliasResolver.resolve("ABC-123", aliases: aliases) == "jira.example.com/issue/ABC-123")
    }

    @Test func regexAliasMustMatchWholeInput() {
        let aliases = [CommandAlias(isRegex: true, alias: "gh/(.+)", target: "https://github.com/{1}")]
        #expect(AliasResolver.resolve("xgh/foo", aliases: aliases) == "xgh/foo")
    }

    @Test func plainAliasWithRegexCharactersMatchesOnlyLiterally() {
        let aliases = [CommandAlias(alias: "c.", target: "x")]
        #expect(AliasResolver.resolve("c.", aliases: aliases) == "x")
        #expect(AliasResolver.resolve("cd", aliases: aliases) == "cd")
    }

    @Test func invalidRegexAliasMatchesNothing() {
        let aliases = [CommandAlias(isRegex: true, alias: "c++(", target: "x")]
        #expect(AliasResolver.resolve("c++(", aliases: aliases) == "c++(")
        #expect(AliasResolver.resolve("c", aliases: aliases) == "c")
    }

    @Test func incompleteAliasesAreIgnored() {
        let aliases = [
            CommandAlias(alias: "calc", target: "  "),
            CommandAlias(alias: "", target: "Calculator.app"),
        ]
        #expect(AliasResolver.resolve("calc", aliases: aliases) == "calc")
        #expect(AliasResolver.resolve("", aliases: aliases) == "")
    }

    @Test(arguments: [
        ("", "", true, false, false),
        ("a", "", false, true, false),
        ("", "b", false, true, false),
        ("a", "b", false, false, true),
    ])
    func aliasValidity(alias: String, target: String, fullyEmpty: Bool, incomplete: Bool, valid: Bool) {
        let a = CommandAlias(alias: alias, target: target)
        #expect(a.isFullyEmpty == fullyEmpty)
        #expect(a.isIncomplete == incomplete)
        #expect(a.isValid == valid)
    }

    // MARK: Aliases saved before the regex flag existed

    @Test(arguments: [
        ("calc", false),
        ("gh/(.+)", true),
        ("c.", true),
        ("c++(", false),
        ("my-app", false),
    ])
    func missingRegexFlagIsInferredFromHowTheAliasUsedToMatch(alias: String, expectedIsRegex: Bool) throws {
        let json = #"[{"id":"B90D1F68-0000-0000-0000-000000000000","alias":"\#(alias)","target":"t"}]"#
        let decoded = try JSONDecoder().decode([CommandAlias].self, from: Data(json.utf8))
        #expect(decoded.first?.isRegex == expectedIsRegex)
    }

    @Test func savedRegexFlagIsKept() throws {
        let original = [CommandAlias(isRegex: true, alias: "calc", target: "t"), CommandAlias(alias: "c.", target: "t")]
        let decoded = try JSONDecoder().decode([CommandAlias].self, from: JSONEncoder().encode(original))
        #expect(decoded == original)
    }
}
