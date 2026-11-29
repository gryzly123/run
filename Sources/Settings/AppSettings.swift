import AppKit
import Observation
import ServiceManagement
import SwiftUI
import RunCore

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

    var resolvedColorScheme: ColorScheme {
        switch self {
        case .system:
            let appearance = NSApp.effectiveAppearance
            return appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .dark : .light
        case .light:
            return .light
        case .dark:
            return .dark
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

@Observable
final class AppSettings {
    @ObservationIgnored private let store: KeyValueStore
    @ObservationIgnored private let loginItem: LoginItemService

    @ObservationIgnored var onHistoryLimitChange: ((Int) -> Void)?
    /// Called when `hotKey` or `isRecordingHotKey` changes.
    @ObservationIgnored var onHotKeyChange: (() -> Void)?

    var launchOnLogin: Bool {
        didSet { applyLaunchOnLogin() }
    }

    /// The global shortcut that shows the Run window.
    var hotKey: HotKey {
        didSet {
            store.set(hotKey, for: Stored.hotKey)
            onHotKeyChange?()
        }
    }

    /// True while the settings window waits for the user to press a new shortcut. Not persisted.
    var isRecordingHotKey = false {
        didSet { onHotKeyChange?() }
    }

    /// True when the system refused to register `hotKey`. Not persisted.
    var hotKeyRegistrationFailed = false

    /// Language code of the interface language (one of `availableLanguageCodes`), or `nil` to follow the system.
    /// macOS picks the app's language at launch, so a change takes effect after relaunching.
    var languageCode: String? {
        didSet {
            store.set(languageCode, for: Stored.languageCode)
            // The per-app language override that macOS itself reads at launch.
            if let languageCode {
                store.set([languageCode], forKey: Self.systemLanguageOverrideKey)
            } else {
                store.removeObject(forKey: Self.systemLanguageOverrideKey)
            }
        }
    }

    /// The value of `languageCode` when the app started, which is the language actually on screen.
    @ObservationIgnored let languageCodeAtLaunch: String?

    /// The languages the app is translated into, source language first.
    static let availableLanguageCodes: [String] = Bundle.main.localizations
        .filter { $0 != "Base" }
        .sorted { ($0 == "en" ? "" : $0) < ($1 == "en" ? "" : $1) }

    private static let systemLanguageOverrideKey = "AppleLanguages"

    var historyLimit: Int {
        didSet {
            store.set(historyLimit, for: Stored.historyLimit)
            onHistoryLimitChange?(historyLimit)
        }
    }

    var visibleSuggestionLimit: Int {
        didSet { store.set(visibleSuggestionLimit, for: Stored.visibleSuggestionLimit) }
    }

    var boldSuggestionCompletion: Bool {
        didSet { store.set(boldSuggestionCompletion, for: Stored.boldSuggestionCompletion) }
    }

    var suggestionEllipsisMode: SuggestionEllipsisMode {
        didSet { store.set(suggestionEllipsisMode, for: Stored.suggestionEllipsisMode) }
    }

    var urlModeEnabled: Bool {
        didSet { store.set(urlModeEnabled, for: Stored.urlModeEnabled) }
    }

    var fileModeEnabled: Bool {
        didSet { store.set(fileModeEnabled, for: Stored.fileModeEnabled) }
    }

    var appModeEnabled: Bool {
        didSet { store.set(appModeEnabled, for: Stored.appModeEnabled) }
    }

    var appNameMatching: AppNameMatching {
        didSet { store.set(appNameMatching, for: Stored.appNameMatching) }
    }

    var directoryModeEnabled: Bool {
        didSet { store.set(directoryModeEnabled, for: Stored.directoryModeEnabled) }
    }

    var openWithSpecifiedAppEnabled: Bool {
        didSet { store.set(openWithSpecifiedAppEnabled, for: Stored.openWithSpecifiedAppEnabled) }
    }

    var hiddenFileSuggestionMode: HiddenFileSuggestionMode {
        didSet { store.set(hiddenFileSuggestionMode, for: Stored.hiddenFileSuggestionMode) }
    }

    var prefillLastCommand: Bool {
        didSet { store.set(prefillLastCommand, for: Stored.prefillLastCommand) }
    }

    var aliases: [CommandAlias] {
        willSet { store.set(newValue.filter(\.isValid), for: Stored.aliases) }
    }

    var runWindowWidth: CGFloat {
        didSet { store.set(runWindowWidth, for: Stored.runWindowWidth) }
    }

    var liquidGlassEnabled: Bool {
        didSet {
            store.set(liquidGlassEnabled, for: Stored.liquidGlassEnabled)
            notifyAppearanceChanged()
        }
    }

    var appearanceMode: AppearanceMode {
        didSet {
            store.set(appearanceMode, for: Stored.appearanceMode)
            notifyAppearanceChanged()
        }
    }

    var cueIconMode: CueIconMode {
        didSet { store.set(cueIconMode, for: Stored.cueIconMode) }
    }

    var iconSize: CGFloat {
        didSet { store.set(iconSize, for: Stored.iconSize) }
    }

    var showCueText: Bool {
        didSet { store.set(showCueText, for: Stored.showCueText) }
    }

    /// Replaces the automatic cue text unless blank.
    var customCueText: String {
        didSet { store.set(customCueText, for: Stored.customCueText) }
    }

    /// Replaces the default window title unless blank.
    var customWindowTitle: String {
        didSet {
            store.set(customWindowTitle, for: Stored.customWindowTitle)
            notifyAppearanceChanged()
        }
    }

    var windowPlacement: WindowPlacementMode {
        didSet { store.set(windowPlacement, for: Stored.windowPlacement) }
    }

    /// Where the Run window was last closed, used by `WindowPlacementMode.last`.
    var lastWindowPosition: RelativeWindowPosition? {
        didSet { store.set(lastWindowPosition, for: Stored.lastWindowPosition) }
    }

    var showButtons: Bool {
        didSet { store.set(showButtons, for: Stored.showButtons) }
    }

    var showExpansionSummary: Bool {
        didSet { store.set(showExpansionSummary, for: Stored.showExpansionSummary) }
    }

    var customCueIconData: Data? {
        didSet { store.set(customCueIconData, for: Stored.customCueIconData) }
    }

    static let appearanceSettingsChanged = Notification.Name("AppSettings.appearanceSettingsChanged")

    private enum Stored {
        static let hotKey = Setting.json("hotKey", default: HotKey.default)
        static let languageCode = Setting<String?>("languageCode")
        static let historyLimit = Setting("historyLimit", default: 30)
        static let visibleSuggestionLimit = Setting("visibleSuggestionLimit", default: 7)
        static let boldSuggestionCompletion = Setting("boldSuggestionCompletion", default: true)
        static let suggestionEllipsisMode = Setting("suggestionEllipsisMode", default: SuggestionEllipsisMode.middle)
        static let urlModeEnabled = Setting("urlModeEnabled", default: true)
        static let fileModeEnabled = Setting("fileModeEnabled", default: true)
        static let appModeEnabled = Setting("appModeEnabled", default: true)
        /// Off by default: matching translated names reads every app bundle's localization files.
        static let appNameMatching = Setting("appNameMatching", default: AppNameMatching.original)
        static let directoryModeEnabled = Setting("directoryModeEnabled", default: true)
        static let openWithSpecifiedAppEnabled = Setting("openWithSpecifiedAppEnabled", default: true)
        static let hiddenFileSuggestionMode = Setting("hiddenFileSuggestionMode", default: HiddenFileSuggestionMode.conditional)
        static let prefillLastCommand = Setting("prefillLastCommand", default: true)
        static let aliases = Setting.json("aliases", default: [CommandAlias(alias: "calc", target: "Calculator.app")])
        static let runWindowWidth = Setting("runWindowWidth", default: CGFloat(420))
        static let liquidGlassEnabled = Setting("vibrancyEnabled", default: false)
        static let appearanceMode = Setting("appearanceMode", default: AppearanceMode.system)
        static let cueIconMode = Setting("menuBarIconMode", default: CueIconMode.window)
        static let iconSize = Setting("iconSize", default: CGFloat(40))
        static let showCueText = Setting("showCueText", default: true)
        /// No longer used: blank custom text now means automatic text. Read once to migrate.
        static let legacyUseCustomCueText = Setting<Bool?>("useCustomCueText")
        static let customCueText = Setting("customCueText", default: "")
        static let customWindowTitle = Setting("customWindowTitle", default: "")
        static let windowPlacement = Setting("windowPlacement", default: WindowPlacementMode.spotlight)
        static let lastWindowPosition = Setting<RelativeWindowPosition?>.json("lastWindowPosition", default: nil)
        static let legacyShowCueIcon = Setting<Bool?>("showCueIcon")
        static let showButtons = Setting("showButtons", default: true)
        static let showExpansionSummary = Setting("showExpansionSummary", default: false)
        static let customCueIconData = Setting<Data?>("customMenuBarIconData")
    }

    init(store: KeyValueStore, loginItem: LoginItemService) {
        self.store = store
        self.loginItem = loginItem
        launchOnLogin = loginItem.isEnabled
        hotKey = store.value(for: Stored.hotKey)
        let storedLanguageCode = store.value(for: Stored.languageCode)
        languageCode = storedLanguageCode
        languageCodeAtLaunch = storedLanguageCode
        historyLimit = store.value(for: Stored.historyLimit)
        visibleSuggestionLimit = store.value(for: Stored.visibleSuggestionLimit)
        boldSuggestionCompletion = store.value(for: Stored.boldSuggestionCompletion)
        suggestionEllipsisMode = store.value(for: Stored.suggestionEllipsisMode)
        urlModeEnabled = store.value(for: Stored.urlModeEnabled)
        fileModeEnabled = store.value(for: Stored.fileModeEnabled)
        appModeEnabled = store.value(for: Stored.appModeEnabled)
        appNameMatching = store.value(for: Stored.appNameMatching)
        directoryModeEnabled = store.value(for: Stored.directoryModeEnabled)
        openWithSpecifiedAppEnabled = store.value(for: Stored.openWithSpecifiedAppEnabled)
        hiddenFileSuggestionMode = store.value(for: Stored.hiddenFileSuggestionMode)
        prefillLastCommand = store.value(for: Stored.prefillLastCommand)
        aliases = store.value(for: Stored.aliases)
        runWindowWidth = store.value(for: Stored.runWindowWidth)
        liquidGlassEnabled = store.value(for: Stored.liquidGlassEnabled)
        appearanceMode = store.value(for: Stored.appearanceMode)
        cueIconMode = store.value(for: Stored.cueIconMode)
        iconSize = store.value(for: Stored.iconSize)
        showCueText = store.value(for: Stored.showCueText)
        customCueText = store.value(for: Stored.customCueText)
        customWindowTitle = store.value(for: Stored.customWindowTitle)
        windowPlacement = store.value(for: Stored.windowPlacement)
        lastWindowPosition = store.value(for: Stored.lastWindowPosition)
        showButtons = store.value(for: Stored.showButtons)
        showExpansionSummary = store.value(for: Stored.showExpansionSummary)
        customCueIconData = store.value(for: Stored.customCueIconData)
        migrateLegacyCustomCueTextSwitch()
        migrateLegacyShowCueIconSwitch()
    }

    /// The cue icon used to have its own on/off switch; a switched-off icon is now the "None" choice.
    private func migrateLegacyShowCueIconSwitch() {
        guard let showCueIcon = store.value(for: Stored.legacyShowCueIcon) else { return }
        if !showCueIcon {
            cueIconMode = .none
        }
        store.removeObject(forKey: Stored.legacyShowCueIcon.key)
    }

    /// Custom cue text used to need a switch turned on; text typed with the switch off was kept but not shown.
    /// Now that any non-blank text is shown, such text is dropped so the cue doesn't change unexpectedly.
    private func migrateLegacyCustomCueTextSwitch() {
        guard let useCustomCueText = store.value(for: Stored.legacyUseCustomCueText) else { return }
        if !useCustomCueText {
            customCueText = ""
        }
        store.removeObject(forKey: Stored.legacyUseCustomCueText.key)
    }

    private func notifyAppearanceChanged() {
        NotificationCenter.default.post(name: AppSettings.appearanceSettingsChanged, object: nil)
    }

    private func applyLaunchOnLogin() {
        guard launchOnLogin != loginItem.isEnabled else { return }
        do {
            try loginItem.setEnabled(launchOnLogin)
        } catch {
            // Keep the toggle in sync with reality when (un)registering fails.
            launchOnLogin = loginItem.isEnabled
        }
    }
}

/// Starting the app at login, abstracted from `SMAppService` so settings can be tested.
protocol LoginItemService {
    var isEnabled: Bool { get }
    func setEnabled(_ enabled: Bool) throws
}

/// `LoginItemService` for test runs: never registered, and registering does nothing.
struct UnavailableLoginItem: LoginItemService {
    var isEnabled: Bool { false }
    func setEnabled(_ enabled: Bool) throws {}
}

struct MainAppLoginItem: LoginItemService {
    var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
