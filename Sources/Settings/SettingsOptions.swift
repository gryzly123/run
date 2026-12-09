import AppKit
import RunCore

// The choices offered by the settings, with the names the settings window shows for them.

enum CueIconMode: String, CaseIterable, Codable {
    // Declaration order is the order in the settings menu.
    case app, appFlat, window, terminal, custom, none

    var localizedName: String {
        switch self {
        case .app:      String(localized: "Application", comment: "Cue icon choice: the app's own icon")
        case .appFlat:  String(localized: "Application (Flat)", comment: "Cue icon choice: a flat, single-colour version of the app's logo")
        case .window:   String(localized: "Window", comment: "Cue icon choice: a window symbol")
        case .terminal: String(localized: "Terminal", comment: "Cue icon choice: a terminal symbol")
        case .custom:   String(localized: "Custom", comment: "Cue icon choice: an image picked by the user")
        case .none:     String(localized: "None", comment: "Cue icon choice: no icon, only the cue text")
        }
    }

    var systemImageName: String? {
        switch self {
        case .window:                        "macwindow.badge.plus"
        case .terminal:                      "apple.terminal"
        case .app, .appFlat, .custom, .none: nil
        }
    }

    /// How much of the icon slot the glyph fills. The flat logo and the terminal symbol look heavier than the
    /// others at the same size, so they are drawn smaller inside the slot; the slot itself keeps the set icon size.
    var glyphScale: CGFloat {
        switch self {
        case .appFlat, .terminal:           0.8
        case .window:                       0.9
        case .app, .window, .custom, .none: 1
        }
    }
}

enum AppearanceMode: String, CaseIterable, Codable {
    case system, light, dark

    var localizedName: String {
        switch self {
        case .system: String(localized: "System", comment: "Theme: follow the system appearance")
        case .light:  String(localized: "Light", comment: "Theme: light appearance")
        case .dark:   String(localized: "Dark", comment: "Theme: dark appearance")
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light:  NSAppearance(named: .aqua)
        case .dark:   NSAppearance(named: .darkAqua)
        }
    }
}

enum SuggestionEllipsisMode: String, CaseIterable, Codable {
    case beginning, middle, end

    var localizedName: String {
        switch self {
        case .beginning: String(localized: "Start", comment: "Where a long suggestion is truncated: at its start")
        case .middle:    String(localized: "Middle", comment: "Where a long suggestion is truncated: in its middle")
        case .end:       String(localized: "End", comment: "Where a long suggestion is truncated: at its end")
        }
    }

    var nsLineBreakMode: NSLineBreakMode {
        switch self {
        case .beginning: .byTruncatingHead
        case .middle:    .byTruncatingMiddle
        case .end:       .byTruncatingTail
        }
    }
}

extension WindowPlacementMode {
    var localizedName: String {
        switch self {
        case .windows:       String(localized: "Windows", comment: "Run window position: bottom left corner, like the Windows Run dialog")
        case .spotlight: String(localized: "Spotlight", comment: "Run window position: centered, a little above the middle, like Spotlight")
        case .center:    String(localized: "Center", comment: "Run window position: the exact middle of the screen")
        case .last:   String(localized: "Last", comment: "Run window position: where the window was last closed")
        }
    }

    var localizedDescription: String {
        switch self {
        case .windows:       String(localized: "The window opens in the bottom left corner of the screen, like the classic Windows Run dialog.")
        case .spotlight: String(localized: "The window opens centered, a little above the middle of the screen.")
        case .center:    String(localized: "The window opens in the exact middle of the screen.")
        case .last:   String(localized: "The window opens where it was last closed, kept in proportion on screens of a different size.")
        }
    }
}

extension AppNameMatching {
    var localizedName: String {
        switch self {
        case .original:  String(localized: "Original names only")
        case .localized: String(localized: "Translated names only")
        case .both:      String(localized: "Original and translated names")
        }
    }

    var localizedDescription: String {
        switch self {
        case .original:  String(localized: "Apps open by their file name, eg. 'Notes.app'.")
        case .localized: String(localized: "Names shown in Finder in the system language, eg. 'Notatki.app' for 'Notes.app'. Slower to look up.")
        case .both:      String(localized: "Either name launches the app. Slower to look up.")
        }
    }
}
