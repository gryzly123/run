import AppKit
import Observation
import ServiceManagement
import SwiftUI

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

enum HiddenFileSuggestionMode: String, CaseIterable, Codable {
    case always
    case conditional
    case never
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

struct CommandAlias: Codable, Identifiable {
    var id: UUID
    var alias: String
    var target: String

    init(id: UUID = UUID(), alias: String, target: String) {
        self.id = id
        self.alias = alias
        self.target = target
    }

    var isFullyEmpty: Bool {
        alias.trimmingCharacters(in: .whitespaces).isEmpty &&
        target.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var isIncomplete: Bool {
        alias.trimmingCharacters(in: .whitespaces).isEmpty !=
        target.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var isValid: Bool { !isFullyEmpty && !isIncomplete }
}

@Observable
final class AppSettings {
    static let shared = AppSettings()

    var launchOnLogin: Bool {
        didSet { applyLaunchOnLogin() }
    }

    var historyLimit: Int {
        didSet {
            save(historyLimit, forKey: Keys.historyLimit)
            HistoryStore.shared.trim(to: historyLimit)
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
                UserDefaults.standard.removeObject(forKey: Keys.customMenuBarIconData)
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

    private init() {
        let defaults = UserDefaults.standard
        launchOnLogin = SMAppService.mainApp.status == .enabled
        historyLimit = defaults.value(forKey: Keys.historyLimit, default: 30)
        visibleSuggestionLimit = defaults.value(forKey: Keys.visibleSuggestionLimit, default: 7)
        boldSuggestionCompletion = defaults.value(forKey: Keys.boldSuggestionCompletion, default: true)
        suggestionEllipsisMode = defaults.value(forKey: Keys.suggestionEllipsisMode, default: .middle)
        urlModeEnabled = defaults.value(forKey: Keys.urlModeEnabled, default: true)
        fileModeEnabled = defaults.value(forKey: Keys.fileModeEnabled, default: true)
        appModeEnabled = defaults.value(forKey: Keys.appModeEnabled, default: true)
        directoryModeEnabled = defaults.value(forKey: Keys.directoryModeEnabled, default: true)
        openWithSpecifiedAppEnabled = defaults.value(forKey: Keys.openWithSpecifiedAppEnabled, default: true)
        hiddenFileSuggestionMode = defaults.value(forKey: Keys.hiddenFileSuggestionMode, default: .conditional)
        prefillLastCommand = defaults.value(forKey: Keys.prefillLastCommand, default: true)
        runWindowWidth = defaults.value(forKey: Keys.runWindowWidth, default: 420)
        vibrancyEnabled = defaults.value(forKey: Keys.vibrancyEnabled, default: false)
        appearanceMode = defaults.value(forKey: Keys.appearanceMode, default: .system)
        menuBarIconMode = defaults.value(forKey: Keys.menuBarIconMode, default: .window)
        iconSize = defaults.value(forKey: Keys.iconSize, default: 40.0)
        showCueText = defaults.value(forKey: Keys.showCueText, default: true)
        showCueIcon = defaults.value(forKey: Keys.showCueIcon, default: true)
        showButtons = defaults.value(forKey: Keys.showButtons, default: true)
        customMenuBarIconData = defaults.data(forKey: Keys.customMenuBarIconData)
        aliases = defaults.decoded([CommandAlias].self, forKey: Keys.aliases, default: Self.defaultAliases)
    }

    private func save(_ value: Any, forKey key: String) {
        UserDefaults.standard.set(value, forKey: key)
    }

    private func saveAliases(_ value: [CommandAlias]) {
        if let data = try? JSONEncoder().encode(value.filter(\.isValid)) {
            UserDefaults.standard.set(data, forKey: Keys.aliases)
        }
    }

    private func notifyAppearanceChanged() {
        NotificationCenter.default.post(name: AppSettings.appearanceSettingsChanged, object: nil)
    }

    private func applyLaunchOnLogin() {
        if launchOnLogin {
            try? SMAppService.mainApp.register()
        } else {
            try? SMAppService.mainApp.unregister()
        }
    }
}

private extension UserDefaults {
    func value<T>(forKey key: String, default defaultValue: T) -> T {
        object(forKey: key) as? T ?? defaultValue
    }

    func value<T: RawRepresentable>(forKey key: String, default defaultValue: T) -> T where T.RawValue == String {
        string(forKey: key).flatMap(T.init(rawValue:)) ?? defaultValue
    }

    func decoded<T: Decodable>(_ type: T.Type, forKey key: String, default defaultValue: T) -> T {
        guard let data = data(forKey: key),
              let decoded = try? JSONDecoder().decode(type, from: data) else {
            return defaultValue
        }
        return decoded
    }
}
