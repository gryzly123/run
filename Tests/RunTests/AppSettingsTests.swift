import RunCore
import Testing
@testable import Run

@Suite struct AppSettingsTests {
    private func makeSettings(_ store: InMemoryKeyValueStore = InMemoryKeyValueStore()) -> AppSettings {
        AppSettings(store: store, loginItem: UnavailableLoginItem())
    }

    // MARK: Cue text

    @Test(arguments: ["", "   ", "\n"])
    func blankCustomCueTextShowsTheAutomaticText(custom: String) {
        let settings = makeSettings()
        settings.customCueText = custom
        #expect(settings.cueText == CueText.automaticText(for: settings.launchModes))
    }

    @Test func customCueTextIsShownWithoutAnyOtherSwitch() {
        let settings = makeSettings()
        settings.customCueText = "What shall we open?"
        #expect(settings.cueText == "What shall we open?")
    }

    @Test func textTypedWhileTheOldCustomCueSwitchWasOffIsDropped() {
        let store = InMemoryKeyValueStore(["useCustomCueText": false, "customCueText": "Hidden draft"])
        let settings = makeSettings(store)

        #expect(settings.customCueText == "")
        #expect(settings.cueText == CueText.automaticText(for: settings.launchModes))
        #expect(store.values["useCustomCueText"] == nil)
        #expect(makeSettings(store).customCueText == "")
    }

    @Test func textShownWhileTheOldCustomCueSwitchWasOnIsKept() {
        let store = InMemoryKeyValueStore(["useCustomCueText": true, "customCueText": "Shown text"])
        let settings = makeSettings(store)

        #expect(settings.cueText == "Shown text")
        #expect(store.values["useCustomCueText"] == nil)
    }

    // MARK: Cue icon

    @Test func cueIconChoicesStartWithApplicationAndEndWithNone() {
        #expect(CueIconMode.allCases == [.app, .appFlat, .window, .terminal, .custom, .none])
        #expect(CueIconMode.allCases.map(\.localizedName) == ["Application", "Application (Flat)", "Window", "Terminal", "Custom", "None"])
    }

    @Test func iconSwitchedOffWithTheOldSwitchBecomesNone() {
        let store = InMemoryKeyValueStore(["showCueIcon": false, "menuBarIconMode": "terminal"])
        let settings = makeSettings(store)

        #expect(settings.cueIconMode == .none)
        #expect(store.values["showCueIcon"] == nil)
        #expect(makeSettings(store).cueIconMode == .none)
    }

    @Test func iconShownWithTheOldSwitchKeepsItsChoice() {
        let store = InMemoryKeyValueStore(["showCueIcon": true, "menuBarIconMode": "terminal"])
        let settings = makeSettings(store)

        #expect(settings.cueIconMode == .terminal)
        #expect(store.values["showCueIcon"] == nil)
    }

    @Test func cueIconChoiceSurvivesARelaunch() {
        let store = InMemoryKeyValueStore()
        makeSettings(store).cueIconMode = .none
        #expect(makeSettings(store).cueIconMode == .none)
    }

    // MARK: Window title

    @Test(arguments: ["", "  ", "\n"])
    func blankWindowTitleUsesTheDefaultTitle(custom: String) {
        let settings = makeSettings()
        settings.customWindowTitle = custom
        #expect(settings.windowTitle == "Run")
        #expect(AppSettings.defaultWindowTitle == "Run")
    }

    @Test func customWindowTitleIsUsedAndPersisted() {
        let store = InMemoryKeyValueStore()
        makeSettings(store).customWindowTitle = "Launcher"
        #expect(makeSettings(store).windowTitle == "Launcher")
    }

    // MARK: Window placement

    @Test func windowOpensLikeSpotlightByDefault() {
        let settings = makeSettings()
        #expect(settings.windowPlacement == .spotlight)
        #expect(settings.lastWindowPosition == nil)
    }

    @Test func placementAndLastPositionSurviveARelaunch() {
        let store = InMemoryKeyValueStore()
        let settings = makeSettings(store)
        settings.windowPlacement = .last
        settings.lastWindowPosition = RelativeWindowPosition(x: 0.25, y: 0.8)

        let relaunched = makeSettings(store)
        #expect(relaunched.windowPlacement == .last)
        #expect(relaunched.lastWindowPosition == RelativeWindowPosition(x: 0.25, y: 0.8))
    }

    @Test func everyPlacementHasADistinctName() {
        let names = WindowPlacementMode.allCases.map(\.localizedName)
        #expect(Set(names).count == WindowPlacementMode.allCases.count)
        #expect(names == ["Windows", "Spotlight", "Center", "Last"])
    }

    // MARK: Limits

    @Test func storedLimitsOutsideTheirRangesArePulledBackIn() {
        let settings = makeSettings(InMemoryKeyValueStore(["visibleSuggestionLimit": 50, "historyLimit": -3]))
        #expect(settings.visibleSuggestionLimit == 20)
        #expect(settings.historyLimit == 0)
    }

    // MARK: History limit

    @MainActor @Test func loweringTheHistoryLimitTrimsTheHistory() async {
        let environment = AppEnvironment.isolated()
        ["/a", "/b", "/c"].forEach(environment.history.add)

        environment.settings.historyLimit = 2
        await settleMainQueue()

        #expect(environment.history.newestFirstEntries == ["/c", "/b"])
    }

    // MARK: Launch modes

    @Test func everyLaunchModeIsOnByDefault() {
        #expect(makeSettings().launchModes == .all)
    }

    @Test func modesSwitchedOffUnderTheOldKeysStayOff() {
        let store = InMemoryKeyValueStore(["fileModeEnabled": false, "urlModeEnabled": true, "openWithSpecifiedAppEnabled": false])
        let settings = makeSettings(store)

        #expect(settings.launchModes == [.apps, .directories, .urls])
        #expect(store.values["fileModeEnabled"] == nil)
        #expect(store.values["urlModeEnabled"] == nil)
        #expect(makeSettings(store).launchModes == [.apps, .directories, .urls])
    }

    // MARK: Aliases

    @Test func aliasesSurviveARelaunch() {
        let store = InMemoryKeyValueStore()
        let aliases = [CommandAlias(alias: "gh/(.+)", target: "https://github.com/{1}"), CommandAlias(alias: "notes", target: "Notes.app")]
        makeSettings(store).aliases = aliases
        #expect(makeSettings(store).aliases == aliases)
    }

    // MARK: App mode

    @Test func appNamesMatchByOriginalNameByDefault() {
        #expect(makeSettings().appNameMatching == .original)
    }

    @Test func everyAppNameMatchingHasADistinctNameAndDescription() {
        let cases = AppNameMatching.allCases
        #expect(Set(cases.map(\.localizedName)).count == cases.count)
        #expect(Set(cases.map(\.localizedDescription)).count == cases.count)
    }
}
