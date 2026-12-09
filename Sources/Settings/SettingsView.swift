import AppKit
import SwiftUI
import RunCore

/// Gives the settings window the chosen appearance, and warns before it closes while the alias draft has
/// incomplete rows, which aren't saved.
private struct SettingsWindowConfigurator: NSViewRepresentable {
    let appearance: NSAppearance?
    @Binding var aliasDraft: [CommandAlias]

    func makeCoordinator() -> Coordinator {
        Coordinator(aliasDraft: $aliasDraft)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        DispatchQueue.main.async {
            context.coordinator.configure(window: view.window, appearance: appearance)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.aliasDraft = $aliasDraft
        DispatchQueue.main.async {
            context.coordinator.configure(window: nsView.window, appearance: appearance)
        }
    }

    final class Coordinator: NSObject, NSWindowDelegate {
        var aliasDraft: Binding<[CommandAlias]>
        private weak var window: NSWindow?
        private weak var previousDelegate: NSWindowDelegate?

        init(aliasDraft: Binding<[CommandAlias]>) {
            self.aliasDraft = aliasDraft
        }

        deinit {
            if window?.delegate === self {
                window?.delegate = previousDelegate
            }
        }

        func configure(window: NSWindow?, appearance: NSAppearance?) {
            guard let window else { return }
            window.appearance = appearance
            guard self.window !== window || window.delegate !== self else { return }

            if self.window?.delegate === self {
                self.window?.delegate = previousDelegate
            }

            self.window = window
            window.collectionBehavior.insert(.moveToActiveSpace)
            previousDelegate = window.delegate
            window.delegate = self
        }

        func windowShouldClose(_ sender: NSWindow) -> Bool {
            aliasDraft.wrappedValue.removeAll(where: \.isFullyEmpty)

            guard aliasDraft.wrappedValue.contains(where: \.isIncomplete) else {
                return previousDelegate?.windowShouldClose?(sender) ?? true
            }

            let alert = NSAlert()
            alert.messageText = String(localized: "Some aliases are incomplete and will not be saved when this window closes.")
            alert.alertStyle = .warning
            alert.addButton(withTitle: String(localized: "Close Anyway"))
            alert.addButton(withTitle: String(localized: "Keep Editing"))

            alert.beginSheetModal(for: sender) { [aliasDraft] response in
                if response == .alertFirstButtonReturn {
                    aliasDraft.wrappedValue.removeAll(where: \.isIncomplete)
                    sender.close()
                }
            }

            return false
        }
    }
}

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var selectedTab = 0
    /// The aliases as edited, incomplete rows included; the complete ones are saved as they change.
    @State private var aliasDraft: [CommandAlias] = []

    var body: some View {
        TabView(selection: $selectedTab) {
            GeneralSettingsPane()
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(0)

            AppearanceSettingsPane()
                .tabItem { Label("Appearance", systemImage: "paintbrush") }
                .tag(1)

            SuggestionsSettingsPane()
                .tabItem { Label("Suggestions", systemImage: "text.magnifyingglass") }
                .tag(2)

            LaunchModesSettingsPane()
                .tabItem { Label("Launch Modes", systemImage: "bolt") }
                .tag(3)

            AliasesTableView(aliases: $aliasDraft)
                .padding()
                .frame(width: 800)
                .fixedSize()
                .tabItem { Label("Aliases", systemImage: "list.bullet.rectangle.portrait") }
                .tag(4)
        }
        .background(SettingsWindowConfigurator(
            appearance: environment.settings.appearanceMode.nsAppearance,
            aliasDraft: $aliasDraft
        ))
        .onAppear { aliasDraft = environment.settings.aliases }
        .onChange(of: aliasDraft) { _, draft in
            environment.settings.aliases = draft.filter(\.isValid)
        }
    }
}

private struct GeneralSettingsPane: View {
    @Environment(AppEnvironment.self) private var environment
    private var settings: AppSettings { environment.settings }

    var body: some View {
        @Bindable var settings = self.settings
        Form {
            Section {
                Toggle("Launch at login", isOn: $settings.launchOnLogin)
                Toggle(isOn: $settings.prefillLastCommand) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Pre-fill last command")
                        Text("Show last command instead of an empty prompt when the Run dialog is opened.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Section {
                Picker(selection: $settings.languageCode) {
                    Text("System", comment: "Language choice: follow the system language").tag(String?.none)
                    Divider()
                    ForEach(AppSettings.availableLanguageCodes, id: \.self) { code in
                        Text(verbatim: Self.nativeName(ofLanguage: code)).tag(String?.some(code))
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Language")
                        if settings.languageCode != settings.languageCodeAtLaunch {
                            Text("Takes effect after Run is relaunched.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                if settings.languageCode != settings.languageCodeAtLaunch {
                    HStack {
                        Spacer()
                        Button("Relaunch") { NSApp.relaunch() }
                    }
                }
            }
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Global shortcut")
                        Text("Shows the Run dialog from any app. Click the shortcut and press a new key combination to change it; Escape cancels.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if settings.hotKeyRegistrationFailed {
                            Text("This shortcut could not be registered. Another app may already be using it.")
                                .font(.caption)
                                .foregroundStyle(.red)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    HStack(spacing: 8) {
                        Spacer()
                        if settings.hotKey != .default, !settings.isRecordingHotKey {
                            Button("Reset") { settings.hotKey = .default }
                        }
                        ShortcutRecorder(hotKey: $settings.hotKey, isRecording: $settings.isRecordingHotKey)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: 400)
        .fixedSize()
    }
}

private extension GeneralSettingsPane {
    /// The language's name in that language, such as "Polski", so it can be found whatever the current language is.
    static func nativeName(ofLanguage code: String) -> String {
        let locale = Locale(identifier: code)
        return locale.localizedString(forIdentifier: code)?.capitalized(with: locale) ?? code
    }
}

private struct AppearanceSettingsPane: View {
    @Environment(AppEnvironment.self) private var environment
    private var settings: AppSettings { environment.settings }

    var body: some View {
        @Bindable var settings = self.settings
        Form {
            Section("Theme") {
                Picker("Mode", selection: $settings.appearanceMode) {
                    ForEach(AppearanceMode.allCases, id: \.self) { mode in
                        Text(verbatim: mode.localizedName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                Toggle("Liquid Glass", isOn: $settings.liquidGlassEnabled)
            }
            Section("Window") {
                LabeledContent {
                    TextField(
                        "Window title",
                        text: $settings.customWindowTitle,
                        prompt: Text(verbatim: AppSettings.defaultWindowTitle)
                    )
                    .labelsHidden()
                    .frame(width: 160)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Window title")
                        Text("Leave empty to use the default title.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                // A pop-up menu rather than segments: four segments don't fit beside the label in every language.
                DescribedMenuPicker(
                    "Position",
                    selection: $settings.windowPlacement,
                    name: \.localizedName,
                    description: \.localizedDescription
                )
            }
            Section("Layout") {
                Toggle(isOn: $settings.showButtons) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Show Buttons")
                        Text("Enter and Escape keys can be used in place of OK and Cancel buttons. The settings window can be opened from the tray icon.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Toggle(isOn: $settings.showExpansionSummary) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Show command expansion")
                        Text("Displays what the typed command will open, with aliases and app names expanded, under the command text field.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Toggle("Show cue", isOn: $settings.showCueText)
            }
            if settings.showCueText {
                Section("Cue") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Custom Cue text")
                        TextField(
                            "Custom Cue text",
                            text: $settings.customCueText,
                            prompt: Text(verbatim: CueText.automaticText(for: settings.launchModes)),
                            axis: .vertical
                        )
                        .labelsHidden()
                        .lineLimit(2...4)
                    }
                    Picker("Cue icon", selection: $settings.cueIconMode) {
                        ForEach(CueIconMode.allCases, id: \.self) { mode in
                            Text(verbatim: mode.localizedName).tag(mode)
                        }
                    }
                    .pickerStyle(.menu)
                    if settings.cueIconMode == .custom {
                        HStack {
                            Spacer()
                            Button("Set Custom Image…") { pickCustomIcon() }
                        }
                    }
                    LabeledContent {
                        HStack(spacing: 8) {
                            Slider(value: $settings.iconSize, in: 32...60, step: 1)
                                .frame(width: 120)
                            Text("\(Int(settings.iconSize)) pt", comment: "Icon size in points. The placeholder is a number")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                                .frame(width: 36, alignment: .trailing)
                        }
                    } label: {
                        Text("Icon size")
                    }
                    .disabled(settings.cueIconMode == .none)
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: 400)
        .fixedSize()
    }

    private func pickCustomIcon() {
        let panel = NSOpenPanel()
        panel.title = String(localized: "Choose an Icon Image")
        panel.allowedContentTypes = [.png, .jpeg, .gif, .tiff, .bmp]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let nsImage = NSImage(contentsOf: url),
              let data = nsImage.scaledPNGData(maxSide: 256) else { return }
        settings.customCueIconData = data
    }
}

private struct SuggestionsSettingsPane: View {
    @Environment(AppEnvironment.self) private var environment
    private var settings: AppSettings { environment.settings }
    private var history: HistoryStore { environment.history }

    var body: some View {
        @Bindable var settings = self.settings
        Form {
            Section("Command history") {
                numericRow("Command history", value: clamped($settings.historyLimit, to: 0...999), range: 0...999)
                historyActionRow(
                    label: "Clear all",
                    description: "Removes every command from the history.",
                    buttonTitle: "Clear All…",
                    action: confirmClearingAllHistory
                )
                historyActionRow(
                    label: "Clear invalid",
                    description: "Removes commands that can no longer be opened, for example because the file, folder, app or alias no longer exists.",
                    buttonTitle: "Clear Invalid",
                    action: clearInvalidHistory
                )
            }
            Section("Appearance") {
                LabeledContent {
                    HStack {
                        TextField("", value: clamped($settings.visibleSuggestionLimit, to: 3...20), format: .number)
                            .frame(width: 56)
                            .multilineTextAlignment(.trailing)
                        Stepper("", value: clamped($settings.visibleSuggestionLimit, to: 3...20), in: 3...20)
                            .labelsHidden()
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Visible suggestions")
                        Text("Determines the number of suggestions that can be displayed without scrolling. Doesn't influence the total number of suggestions displayed.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Toggle("Bold suggestion completion", isOn: $settings.boldSuggestionCompletion)
                LabeledContent {
                    Picker("", selection: $settings.suggestionEllipsisMode) {
                        ForEach(SuggestionEllipsisMode.allCases, id: \.self) { mode in
                            Text(verbatim: mode.localizedName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ellipsizing")
                        Text("If a suggestion cannot be fully displayed, determine which part of the text should be trimmed using the triple dot character.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Section("Hidden file suggestions") {
                Picker("", selection: $settings.hiddenFileSuggestionMode) {
                    Text("Show always").tag(HiddenFileSuggestionMode.always)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Show conditionally")
                        Text("Hidden files and directories appear only when the dot character is typed into the command text field.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .tag(HiddenFileSuggestionMode.conditional)
                    Text("Never show").tag(HiddenFileSuggestionMode.never)
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: 400)
        .fixedSize()
    }

    private func historyActionRow(
        label: LocalizedStringKey,
        description: LocalizedStringKey,
        buttonTitle: LocalizedStringKey,
        action: @escaping () -> Void
    ) -> some View {
        LabeledContent {
            Button(buttonTitle, action: action)
                .disabled(history.newestFirstEntries.isEmpty)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func confirmClearingAllHistory() {
        let entryCount = history.newestFirstEntries.count
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = String(localized: "Clear the entire command history?")
        alert.informativeText = String(
            localized: "\(entryCount) commands will be removed. This cannot be undone.",
            comment: "The placeholder is the number of commands in the history; has plural forms"
        )
        alert.addButton(withTitle: String(localized: "OK"))
        alert.addButton(withTitle: String(localized: "Cancel"))

        present(alert) { [history] response in
            if response == .alertFirstButtonReturn {
                history.removeAll()
            }
        }
    }

    private func clearInvalidHistory() {
        environment.refreshApps()
        let removedEntryCount = history.removeAll(where: environment.resolver.cannotResolve)

        let alert = NSAlert()
        alert.alertStyle = .informational
        if removedEntryCount == 0 {
            alert.messageText = String(localized: "No invalid commands found")
            alert.informativeText = String(localized: "Every command in the history can still be opened.")
        } else {
            alert.messageText = String(
                localized: "Removed \(removedEntryCount) invalid commands",
                comment: "The placeholder is the number of commands removed from the history; has plural forms"
            )
        }
        alert.addButton(withTitle: String(localized: "OK"))

        present(alert) { _ in }
    }

    private func present(_ alert: NSAlert, completion: @escaping (NSApplication.ModalResponse) -> Void) {
        if let window = NSApp.keyWindow {
            alert.beginSheetModal(for: window, completionHandler: completion)
        } else {
            completion(alert.runModal())
        }
    }
}

private struct LaunchModesSettingsPane: View {
    @Environment(AppEnvironment.self) private var environment
    private var settings: AppSettings { environment.settings }

    var body: some View {
        @Bindable var settings = self.settings
        Form {
            Section {
                modeToggle(
                    label: "File",
                    description: "Open files. Paths must be absolute (starting with / or ~)",
                    isOn: $settings.launchModes.contains(.files)
                )
                modeToggle(
                    label: "Directory",
                    description: "Open folders. Paths must be absolute (starting with / or ~)",
                    isOn: $settings.launchModes.contains(.directories)
                )
                modeToggle(
                    label: "Application",
                    description: "Launch apps by name (from /Applications and ~/Applications). Supports lowercase no-whitespace matching, eg. 'appstore' will open 'App Store.app'",
                    isOn: $settings.launchModes.contains(.apps)
                )
                modeToggle(
                    label: "URL",
                    description: "Open HTTP/HTTPS/FTP links in the default browser. A bare hostname ending with '.app' is not opened, so that mistyped app names don't open webpages; add a protocol prefix, a port or a slash at the end to open it",
                    isOn: $settings.launchModes.contains(.urls)
                )
            }
            // Everything here only works through app lookup, so it goes away with App mode instead of being grayed out.
            if settings.launchModes.contains(.apps) {
                Section("App mode settings") {
                    DescribedMenuPicker(
                        "Application names",
                        selection: $settings.appNameMatching,
                        name: \.localizedName,
                        description: \.localizedDescription
                    )
                    modeToggle(
                        label: "Open with specified app",
                        description: settings.launchModes.allowsPaths
                            ? "If file or directory ends with @appname, it is opened with this app rather than the system default."
                            : "Opening a file or directory with @appname needs File or Directory mode enabled.",
                        isOn: $settings.launchModes.contains(.openWithSpecifiedApp)
                    )
                    .disabled(!settings.launchModes.allowsPaths)
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: 400)
        .fixedSize()
    }
}

/// A pop-up menu with the chosen option's description under it. Every description is laid out but only the
/// chosen one shown, so the row keeps the height of the longest and nothing below it moves when the choice changes.
private struct DescribedMenuPicker<Option: Hashable & CaseIterable>: View where Option.AllCases: RandomAccessCollection {
    let title: LocalizedStringKey
    @Binding var selection: Option
    let name: (Option) -> String
    let description: (Option) -> String

    init(
        _ title: LocalizedStringKey,
        selection: Binding<Option>,
        name: @escaping (Option) -> String,
        description: @escaping (Option) -> String
    ) {
        self.title = title
        _selection = selection
        self.name = name
        self.description = description
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker(title, selection: $selection) {
                ForEach(Array(Option.allCases), id: \.self) { option in
                    Text(verbatim: name(option)).tag(option)
                }
            }
            .pickerStyle(.menu)
            ZStack(alignment: .topLeading) {
                ForEach(Array(Option.allCases), id: \.self) { option in
                    Text(verbatim: description(option))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .opacity(option == selection ? 1 : 0)
                        .accessibilityHidden(option != selection)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

private func numericRow(_ label: LocalizedStringKey, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
    HStack {
        Text(label)
        Spacer()
        TextField("", value: value, format: .number)
            .frame(width: 56)
            .multilineTextAlignment(.trailing)
        Stepper("", value: value, in: range)
            .labelsHidden()
    }
}

private func modeToggle(label: LocalizedStringKey, description: LocalizedStringKey, isOn: Binding<Bool>) -> some View {
    Toggle(isOn: isOn) {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
            Text(description)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private extension Binding where Value: OptionSet, Value.Element == Value {
    /// Whether `member` is in the set, as a switch that adds or removes it.
    func contains(_ member: Value) -> Binding<Bool> {
        Binding<Bool>(
            get: { wrappedValue.contains(member) },
            set: { isOn in
                if isOn {
                    wrappedValue.insert(member)
                } else {
                    wrappedValue.remove(member)
                }
            }
        )
    }
}

private func clamped(_ value: Binding<Int>, to range: ClosedRange<Int>) -> Binding<Int> {
    Binding(
        get: { value.wrappedValue },
        set: { value.wrappedValue = $0.clamped(to: range) }
    )
}

private extension NSImage {
    func scaledPNGData(maxSide: CGFloat) -> Data? {
        guard let source = cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }

        let srcW = CGFloat(source.width)
        let srcH = CGFloat(source.height)
        let scale = maxSide / max(srcW, srcH)
        let targetW = Int((srcW * scale).rounded())
        let targetH = Int((srcH * scale).rounded())

        guard let ctx = CGContext(
            data: nil,
            width: targetW,
            height: targetH,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.interpolationQuality = .high
        ctx.draw(source, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))

        guard let scaled = ctx.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: scaled).representation(using: .png, properties: [:])
    }
}

#Preview {
    SettingsView()
        .environment(AppEnvironment.isolated())
}
