import AppKit
import Observation
import ServiceManagement
import SwiftUI
import RunCore

enum MenuBarIconMode: String, CaseIterable, Codable {
    case window, terminal, app, custom

    var localizedName: String {
        switch self {
        case .window:   "Window"
        case .terminal: "Terminal"
        case .app:      "App"
        case .custom:   "Custom"
        }
    }

    var systemImageName: String? {
        switch self {
        case .window:          "macwindow.badge.plus"
        case .terminal:        "apple.terminal"
        case .app, .custom:    nil
        }
    }
}

enum AppearanceMode: String, CaseIterable, Codable {
    case system, light, dark

    var localizedName: String {
        switch self {
        case .system: "System"
        case .light:  "Light"
        case .dark:   "Dark"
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
        case .beginning: "Start"
        case .middle:    "Middle"
        case .end:       "End"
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

@Observable
final class AppSettings {
    @ObservationIgnored private let store: KeyValueStore
    @ObservationIgnored private let loginItem: LoginItemService

    @ObservationIgnored var onHistoryLimitChange: ((Int) -> Void)?

    var launchOnLogin: Bool {
        didSet { applyLaunchOnLogin() }
    }

    var historyLimit: Int {
        didSet {
            save(historyLimit, forKey: Keys.historyLimit)
            onHistoryLimitChange?(historyLimit)
        }
    }

    var visibleSuggestionLimit: Int {
        didSet { save(visibleSuggestionLimit, forKey: Keys.visibleSuggestionLimit) }
    }

    var boldSuggestionCompletion: Bool {
        didSet { save(boldSuggestionCompletion, forKey: Keys.boldSuggestionCompletion) }
    }

    var suggestionEllipsisMode: SuggestionEllipsisMode {
        didSet { save(suggestionEllipsisMode.rawValue, forKey: Keys.suggestionEllipsisMode) }
    }

    var urlModeEnabled: Bool {
        didSet { save(urlModeEnabled, forKey: Keys.urlModeEnabled) }
    }

    var fileModeEnabled: Bool {
        didSet { save(fileModeEnabled, forKey: Keys.fileModeEnabled) }
    }

    var appModeEnabled: Bool {
        didSet { save(appModeEnabled, forKey: Keys.appModeEnabled) }
    }

    var directoryModeEnabled: Bool {
        didSet { save(directoryModeEnabled, forKey: Keys.directoryModeEnabled) }
    }

    var openWithSpecifiedAppEnabled: Bool {
        didSet { save(openWithSpecifiedAppEnabled, forKey: Keys.openWithSpecifiedAppEnabled) }
    }

    var hiddenFileSuggestionMode: HiddenFileSuggestionMode {
        didSet { save(hiddenFileSuggestionMode.rawValue, forKey: Keys.hiddenFileSuggestionMode) }
    }

    var prefillLastCommand: Bool {
        didSet { save(prefillLastCommand, forKey: Keys.prefillLastCommand) }
    }

    var aliases: [CommandAlias] {
        willSet { saveAliases(newValue) }
    }

    var runWindowWidth: CGFloat {
        didSet { save(runWindowWidth, forKey: Keys.runWindowWidth) }
    }

    var vibrancyEnabled: Bool {
        didSet {
            save(vibrancyEnabled, forKey: Keys.vibrancyEnabled)
            notifyAppearanceChanged()
        }
    }

    var appearanceMode: AppearanceMode {
        didSet {
            save(appearanceMode.rawValue, forKey: Keys.appearanceMode)
            notifyAppearanceChanged()
        }
    }

    var menuBarIconMode: MenuBarIconMode {
        didSet { save(menuBarIconMode.rawValue, forKey: Keys.menuBarIconMode) }
    }

    var iconSize: CGFloat {
        didSet { save(iconSize, forKey: Keys.iconSize) }
    }

    var showCueText: Bool {
        didSet { save(showCueText, forKey: Keys.showCueText) }
    }

    var showCueIcon: Bool {
        didSet { save(showCueIcon, forKey: Keys.showCueIcon) }
    }

    var showButtons: Bool {
        didSet { save(showButtons, forKey: Keys.showButtons) }
    }

    var customMenuBarIconData: Data? {
        didSet {
            if let data = customMenuBarIconData {
                save(data, forKey: Keys.customMenuBarIconData)
            } else {
                store.removeObject(forKey: Keys.customMenuBarIconData)
            }
        }
    }

    static let appearanceSettingsChanged = Notification.Name("AppSettings.appearanceSettingsChanged")

    private enum Keys {
        static let historyLimit = "historyLimit"
        static let visibleSuggestionLimit = "visibleSuggestionLimit"
        static let boldSuggestionCompletion = "boldSuggestionCompletion"
        static let suggestionEllipsisMode = "suggestionEllipsisMode"
        static let urlModeEnabled = "urlModeEnabled"
        static let fileModeEnabled = "fileModeEnabled"
        static let appModeEnabled = "appModeEnabled"
        static let directoryModeEnabled = "directoryModeEnabled"
        static let openWithSpecifiedAppEnabled = "openWithSpecifiedAppEnabled"
        static let hiddenFileSuggestionMode = "hiddenFileSuggestionMode"
        static let prefillLastCommand = "prefillLastCommand"
        static let aliases = "aliases"
        static let runWindowWidth = "runWindowWidth"
        static let vibrancyEnabled = "vibrancyEnabled"
        static let appearanceMode = "appearanceMode"
        static let menuBarIconMode = "menuBarIconMode"
        static let iconSize = "iconSize"
        static let showCueText = "showCueText"
        static let showCueIcon = "showCueIcon"
        static let showButtons = "showButtons"
        static let customMenuBarIconData = "customMenuBarIconData"
    }

    private static let defaultAliases: [CommandAlias] = [
        CommandAlias(alias: "calc", target: "Calculator.app")
    ]

    init(store: KeyValueStore, loginItem: LoginItemService) {
        self.store = store
        self.loginItem = loginItem
        launchOnLogin = loginItem.isEnabled
        historyLimit = store.value(forKey: Keys.historyLimit, default: 30)
        visibleSuggestionLimit = store.value(forKey: Keys.visibleSuggestionLimit, default: 7)
        boldSuggestionCompletion = store.value(forKey: Keys.boldSuggestionCompletion, default: true)
        suggestionEllipsisMode = store.value(forKey: Keys.suggestionEllipsisMode, default: .middle)
        urlModeEnabled = store.value(forKey: Keys.urlModeEnabled, default: true)
        fileModeEnabled = store.value(forKey: Keys.fileModeEnabled, default: true)
        appModeEnabled = store.value(forKey: Keys.appModeEnabled, default: true)
        directoryModeEnabled = store.value(forKey: Keys.directoryModeEnabled, default: true)
        openWithSpecifiedAppEnabled = store.value(forKey: Keys.openWithSpecifiedAppEnabled, default: true)
        hiddenFileSuggestionMode = store.value(forKey: Keys.hiddenFileSuggestionMode, default: .conditional)
        prefillLastCommand = store.value(forKey: Keys.prefillLastCommand, default: true)
        runWindowWidth = store.value(forKey: Keys.runWindowWidth, default: 420)
        vibrancyEnabled = store.value(forKey: Keys.vibrancyEnabled, default: false)
        appearanceMode = store.value(forKey: Keys.appearanceMode, default: .system)
        menuBarIconMode = store.value(forKey: Keys.menuBarIconMode, default: .window)
        iconSize = store.value(forKey: Keys.iconSize, default: 40.0)
        showCueText = store.value(forKey: Keys.showCueText, default: true)
        showCueIcon = store.value(forKey: Keys.showCueIcon, default: true)
        showButtons = store.value(forKey: Keys.showButtons, default: true)
        customMenuBarIconData = store.object(forKey: Keys.customMenuBarIconData) as? Data
        aliases = store.decoded([CommandAlias].self, forKey: Keys.aliases, default: Self.defaultAliases)
    }

    private func save(_ value: Any, forKey key: String) {
        store.set(value, forKey: key)
    }

    private func saveAliases(_ value: [CommandAlias]) {
        if let data = try? JSONEncoder().encode(value.filter(\.isValid)) {
            store.set(data, forKey: Keys.aliases)
        }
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
