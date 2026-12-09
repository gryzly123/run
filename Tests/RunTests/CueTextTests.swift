import RunCore
import Testing
@testable import Run

@Suite struct CueTextTests {
    private func options(app: Bool = false, file: Bool = false, directory: Bool = false, url: Bool = false) -> LaunchModes {
        var modes: LaunchModes = []
        if app { modes.insert(.apps) }
        if file { modes.insert(.files) }
        if directory { modes.insert(.directories) }
        if url { modes.insert(.urls) }
        return modes
    }

    @Test func listsEverythingWhenAllModesAreEnabled() {
        #expect(CueText.automaticText(for: LaunchModes.all)
            == "Type the name of a program, folder, document, or Internet resource, and macOS will open it for you.")
    }

    @Test func leavesOutDisabledModes() {
        #expect(CueText.automaticText(for: options(app: true, file: true, directory: true))
            == "Type the name of a program, folder, or document, and macOS will open it for you.")
        #expect(CueText.automaticText(for: options(app: true, url: true))
            == "Type the name of a program or Internet resource, and macOS will open it for you.")
        #expect(CueText.automaticText(for: options(file: true))
            == "Type the name of a document, and macOS will open it for you.")
    }

    @Test func articleMatchesTheFirstListedThing() {
        #expect(CueText.automaticText(for: options(url: true))
            == "Type the name of an Internet resource, and macOS will open it for you.")
    }

    @Test func saysSoWhenNoModeIsEnabled() {
        #expect(CueText.automaticText(for: options())
            == "All launch modes are turned off. Turn one on in Settings to open something.")
    }

    @Test func customTextReplacesTheAutomaticOne() {
        #expect(CueText.text(custom: "What shall we open?", modes: LaunchModes.all) == "What shall we open?")
    }

    @Test(arguments: [nil, "", "  \n"])
    func blankCustomTextFallsBackToTheAutomaticOne(custom: String?) {
        let allModes = LaunchModes.all
        #expect(CueText.text(custom: custom, modes: allModes) == CueText.automaticText(for: allModes))
    }
}
