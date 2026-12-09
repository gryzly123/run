import AppKit
import Observation
import ServiceManagement
import SwiftUI
import RunCore

@Observable
final class AppSettings {
    @ObservationIgnored private let store: KeyValueStore
    @ObservationIgnored private let loginItem: LoginItemService

    var launchOnLogin: Bool {
        didSet { applyLaunchOnLogin() }
    }

    /// The global shortcut that shows the Run window.
    var hotKey: HotKey {
        didSet { store.set(hotKey, for: Stored.hotKey) }
    }

    /// True while the settings window waits for the user to press a new shortcut. Not persisted.
    var isRecordingHotKey = false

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

    static let historyLimitRange = 0...999

    var historyLimit: Int {
        didSet { store.set(historyLimit, for: Stored.historyLimit) }
    }

    /// How many suggestions show without scrolling.
    static let visibleSuggestionLimitRange = 3...20

    var visibleSuggestionLimit: Int {
        didSet { store.set(visibleSuggestionLimit, for: Stored.visibleSuggestionLimit) }
    }

    var boldSuggestionCompletion: Bool {
        didSet { store.set(boldSuggestionCompletion, for: Stored.boldSuggestionCompletion) }
    }

    var suggestionEllipsisMode: SuggestionEllipsisMode {
        didSet { store.set(suggestionEllipsisMode, for: Stored.suggestionEllipsisMode) }
    }

    var launchModes: LaunchModes {
        didSet { store.set(launchModes, for: Stored.launchModes) }
    }

    var appNameMatching: AppNameMatching {
        didSet { store.set(appNameMatching, for: Stored.appNameMatching) }
    }

    var hiddenFileSuggestionMode: HiddenFileSuggestionMode {
        didSet { store.set(hiddenFileSuggestionMode, for: Stored.hiddenFileSuggestionMode) }
    }

    var prefillLastCommand: Bool {
        didSet { store.set(prefillLastCommand, for: Stored.prefillLastCommand) }
    }

    /// Complete aliases only: the settings window edits a draft and passes on the complete ones.
    var aliases: [CommandAlias] {
        didSet { store.set(aliases, for: Stored.aliases) }
    }

    var runWindowWidth: CGFloat {
        didSet { store.set(runWindowWidth, for: Stored.runWindowWidth) }
    }

    var liquidGlassEnabled: Bool {
        didSet { store.set(liquidGlassEnabled, for: Stored.liquidGlassEnabled) }
    }

    var appearanceMode: AppearanceMode {
        didSet { store.set(appearanceMode, for: Stored.appearanceMode) }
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
        didSet { store.set(customWindowTitle, for: Stored.customWindowTitle) }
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

    private enum Stored {
        static let hotKey = Setting.json("hotKey", default: HotKey.default)
        static let languageCode = Setting<String?>("languageCode")
        static let historyLimit = Setting("historyLimit", default: 30)
        static let visibleSuggestionLimit = Setting("visibleSuggestionLimit", default: 7)
        static let boldSuggestionCompletion = Setting("boldSuggestionCompletion", default: true)
        static let suggestionEllipsisMode = Setting("suggestionEllipsisMode", default: SuggestionEllipsisMode.middle)
        static let launchModes = Setting.json("launchModes", default: LaunchModes.all)
        /// No longer used: each launch mode had its own switch. Read once to migrate.
        static let legacyLaunchModeSwitches: [(setting: Setting<Bool?>, mode: LaunchModes)] = [
            (Setting("appModeEnabled"), .apps),
            (Setting("fileModeEnabled"), .files),
            (Setting("directoryModeEnabled"), .directories),
            (Setting("urlModeEnabled"), .urls),
            (Setting("openWithSpecifiedAppEnabled"), .openWithSpecifiedApp),
        ]
        /// Off by default: matching translated names reads every app bundle's localization files.
        static let appNameMatching = Setting("appNameMatching", default: AppNameMatching.original)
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
        historyLimit = store.value(for: Stored.historyLimit).clamped(to: Self.historyLimitRange)
        visibleSuggestionLimit = store.value(for: Stored.visibleSuggestionLimit).clamped(to: Self.visibleSuggestionLimitRange)
        boldSuggestionCompletion = store.value(for: Stored.boldSuggestionCompletion)
        suggestionEllipsisMode = store.value(for: Stored.suggestionEllipsisMode)
        launchModes = store.value(for: Stored.launchModes)
        appNameMatching = store.value(for: Stored.appNameMatching)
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
        migrateLegacyLaunchModeSwitches()
    }

    /// Each launch mode used to be stored under its own key; a mode switched off there stays off.
    private func migrateLegacyLaunchModeSwitches() {
        let legacySwitches = Stored.legacyLaunchModeSwitches.compactMap { legacy in
            store.value(for: legacy.setting).map { (isOn: $0, mode: legacy.mode) }
        }
        guard !legacySwitches.isEmpty else { return }
        for legacySwitch in legacySwitches where !legacySwitch.isOn {
            launchModes.remove(legacySwitch.mode)
        }
        Stored.legacyLaunchModeSwitches.forEach { store.removeObject(forKey: $0.setting.key) }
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

extension AppSettings {
    /// The Run window's title: the user's own, or the default one when that is blank.
    var windowTitle: String {
        customWindowTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Self.defaultWindowTitle : customWindowTitle
    }

    static var defaultWindowTitle: String {
        String(localized: "Run", comment: "Title of the Run window")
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
