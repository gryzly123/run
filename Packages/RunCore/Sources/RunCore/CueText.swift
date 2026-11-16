import Foundation

/// The hint shown above the command field in the Run window.
public enum CueText {
    /// The user's `custom` text when it isn't blank; otherwise a sentence naming what the enabled launch modes can open.
    public static func text(custom: String? = nil, options: CommandResolver.Options) -> String {
        if let custom, !custom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return custom
        }
        return automaticText(for: options)
    }

    /// "Type the name of a program, folder, document, or Internet resource, and macOS will open it for you.",
    /// listing only what the enabled launch modes can open.
    public static func automaticText(for options: CommandResolver.Options) -> String {
        let openableThings = [
            (options.appModeEnabled, (article: "a", noun: "program")),
            (options.directoryModeEnabled, (article: "a", noun: "folder")),
            (options.fileModeEnabled, (article: "a", noun: "document")),
            (options.urlModeEnabled, (article: "an", noun: "Internet resource")),
        ].filter(\.0).map(\.1)

        guard let first = openableThings.first else {
            return "All launch modes are turned off. Turn one on in Settings to open something."
        }
        let list = disjunction(of: openableThings.map(\.noun))
        return "Type the name of \(first.article) \(list), and macOS will open it for you."
    }

    private static func disjunction(of items: [String]) -> String {
        switch items.count {
        case 0, 1:
            return items.first ?? ""
        case 2:
            return "\(items[0]) or \(items[1])"
        default:
            return "\(items.dropLast().joined(separator: ", ")), or \(items[items.count - 1])"
        }
    }
}
