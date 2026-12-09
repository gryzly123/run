import Foundation

public struct CommandAlias: Codable, Identifiable, Equatable {
    public var id: UUID
    public var isRegex: Bool
    public var alias: String
    public var target: String

    public init(id: UUID = UUID(), isRegex: Bool = false, alias: String, target: String) {
        self.id = id
        self.isRegex = isRegex
        self.alias = alias
        self.target = target
    }

    private enum CodingKeys: String, CodingKey {
        case id, isRegex, alias, target
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        alias = try container.decode(String.self, forKey: .alias)
        target = try container.decode(String.self, forKey: .target)
        isRegex = try container.decodeIfPresent(Bool.self, forKey: .isRegex)
            ?? Self.wasMatchedAsRegexBeforeFlagExisted(alias)
    }

    static func wasMatchedAsRegexBeforeFlagExisted(_ alias: String) -> Bool {
        let regexMetacharacters = CharacterSet(charactersIn: #"\^$.|?*+()[]{}"#)
        guard alias.rangeOfCharacter(from: regexMetacharacters) != nil else { return false }
        return (try? NSRegularExpression(pattern: alias)) != nil
    }

    public var isFullyEmpty: Bool {
        alias.trimmingCharacters(in: .whitespaces).isEmpty &&
        target.trimmingCharacters(in: .whitespaces).isEmpty
    }

    public var isIncomplete: Bool {
        alias.trimmingCharacters(in: .whitespaces).isEmpty !=
        target.trimmingCharacters(in: .whitespaces).isEmpty
    }

    public var isValid: Bool { !isFullyEmpty && !isIncomplete }
}

public enum AliasResolver {
    /// Plain aliases win over regex aliases. A regex alias must match the whole input;
    /// its target may reference capture groups as `{1}`, `{2}`, …
    public static func resolve(_ input: String, aliases: [CommandAlias]) -> String {
        let aliases = aliases.filter(\.isValid)
        if let exact = aliases.first(where: { !$0.isRegex && $0.alias == input }) {
            return exact.target
        }
        for alias in aliases where alias.isRegex {
            if let resolved = regexResolve(input: input, pattern: alias.alias, target: alias.target) {
                return resolved
            }
        }
        return input
    }

    static func regexResolve(input: String, pattern: String, target: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let fullRange = NSRange(input.startIndex..., in: input)
        guard let match = regex.firstMatch(in: input, range: fullRange),
              NSEqualRanges(match.range, fullRange) else { return nil }

        var result = target
        for i in 1..<match.numberOfRanges {
            guard let captureRange = Range(match.range(at: i), in: input) else { continue }
            result = result.replacingOccurrences(of: "{\(i)}", with: String(input[captureRange]))
        }
        return result
    }
}
