import Foundation
import RunCore

/// The hint shown above the command field in the Run window.
enum CueText {
    /// The user's `custom` text when it isn't blank; otherwise a sentence naming what the enabled launch modes can open.
    static func text(custom: String? = nil, modes: LaunchModes) -> String {
        if let custom, !custom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return custom
        }
        return automaticText(for: modes)
    }

    /// "Type the name of a program, folder, document, or Internet resource, and macOS will open it for you.",
    /// listing only what the enabled launch modes can open.
    ///
    /// The sentence is assembled from a list of nouns. Each noun has two translatable forms, one for the first place
    /// in the list and one for any later place: English puts an article on the first only.
    static func automaticText(for modes: LaunchModes) -> String {
        let openableThings: [(first: String, later: String)] = [
            (LaunchModes.apps, (
                String(localized: "a program", comment: "Cue text, first item in the list of things to type the name of: “Type the name of a program, folder, …”"),
                String(localized: "program", comment: "Cue text, later item in the list of things to type the name of: “Type the name of a folder, program, …”")
            )),
            (LaunchModes.directories, (
                String(localized: "a folder", comment: "Cue text, first item in the list of things to type the name of: “Type the name of a folder, document, …”"),
                String(localized: "folder", comment: "Cue text, later item in the list of things to type the name of: “Type the name of a program, folder, …”")
            )),
            (LaunchModes.files, (
                String(localized: "a document", comment: "Cue text, first item in the list of things to type the name of: “Type the name of a document, or Internet resource, …”"),
                String(localized: "document", comment: "Cue text, later item in the list of things to type the name of: “Type the name of a program, folder, document, …”")
            )),
            (LaunchModes.urls, (
                String(localized: "an Internet resource", comment: "Cue text, first item in the list of things to type the name of: “Type the name of an Internet resource, …”"),
                String(localized: "Internet resource", comment: "Cue text, later item in the list of things to type the name of: “Type the name of a program or Internet resource, …”")
            )),
        ].filter { modes.contains($0.0) }.map(\.1)

        guard let firstThing = openableThings.first else {
            return String(localized: "All launch modes are turned off. Turn one on in Settings to open something.", comment: "Cue text when no launch mode is enabled")
        }

        // Joined in the app's language, not the system's: an "or" from another language would look wrong in the sentence.
        let list = ([firstThing.first] + openableThings.dropFirst().map(\.later))
            .formatted(.list(type: .or).locale(Bundle.main.preferredLocale))
        return String(
            localized: "Type the name of \(list), and macOS will open it for you.",
            comment: "Cue text. The placeholder is a list such as “a program, folder, document, or Internet resource”"
        )
    }
}

extension AppSettings {
    /// The hint above the command field: the user's own text, or one describing the enabled launch modes.
    var cueText: String {
        CueText.text(custom: customCueText, modes: launchModes)
    }
}

extension Bundle {
    /// The locale of the localization this bundle actually loads its strings from.
    var preferredLocale: Locale {
        Locale(identifier: preferredLocalizations.first ?? "en")
    }
}
