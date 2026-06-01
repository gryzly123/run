import AppKit
import SwiftUI

private struct SettingsCloseValidator: NSViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        DispatchQueue.main.async {
            context.coordinator.configure(window: view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            context.coordinator.configure(window: nsView.window)
        }
    }

    final class Coordinator: NSObject, NSWindowDelegate {
        private weak var window: NSWindow?
        private weak var previousDelegate: NSWindowDelegate?

        deinit {
            if window?.delegate === self {
                window?.delegate = previousDelegate
            }
        }

        func configure(window: NSWindow?) {
            guard let window, self.window !== window || window.delegate !== self else { return }

            if self.window?.delegate === self {
                self.window?.delegate = previousDelegate
            }

            self.window = window
            previousDelegate = window.delegate
            window.delegate = self
        }

        func windowShouldClose(_ sender: NSWindow) -> Bool {
            let settings = AppSettings.shared
            settings.aliases.removeAll(where: \.isFullyEmpty)

            guard settings.aliases.contains(where: \.isIncomplete) else {
                return previousDelegate?.windowShouldClose?(sender) ?? true
            }

            let alert = NSAlert()
            alert.messageText = "Some aliases are incomplete and will not be saved when this window closes."
            alert.alertStyle = .warning
            alert.addButton(withTitle: "Close Anyway")
            alert.addButton(withTitle: "Keep Editing")

            alert.beginSheetModal(for: sender) { response in
                if response == .alertFirstButtonReturn {
                    settings.aliases.removeAll(where: \.isIncomplete)
                    sender.close()
                }
            }

            return false
        }
    }
}

struct SettingsView: View {
    @Bindable private var settings = AppSettings.shared
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            GeneralSettingsPane()
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(0)

            AppearanceSettingsPane()
                .tabItem { Label("Appearance", systemImage: "paintbrush") }
                .tag(1)

            LaunchModesSettingsPane()
                .tabItem { Label("Launch Modes", systemImage: "bolt") }
                .tag(2)

            AliasesSettingsPane()
                .tabItem { Label("Aliases", systemImage: "list.bullet.rectangle.portrait") }
                .tag(3)
        }
        .preferredColorScheme(settings.appearanceMode.resolvedColorScheme)
        .background(SettingsCloseValidator())
    }
}

private struct GeneralSettingsPane: View {
    @Bindable private var settings = AppSettings.shared

    var body: some View {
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
                numericRow("Command history", value: clamped($settings.historyLimit, to: 0...999), range: 0...999)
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
}

private struct AppearanceSettingsPane: View {
    @Bindable private var settings = AppSettings.shared

    var body: some View {
        Form {
            Section {
                Picker("Mode", selection: $settings.appearanceMode) {
                    ForEach(AppearanceMode.allCases, id: \.self) { mode in
                        Text(mode.localizedName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                Toggle("Vibrancy", isOn: $settings.vibrancyEnabled)
                numericRow("Visible suggestions", value: clamped($settings.visibleSuggestionLimit, to: 3...20), range: 3...20)
                Toggle("Bold suggestion completion", isOn: $settings.boldSuggestionCompletion)
                LabeledContent {
                    Picker("", selection: $settings.suggestionEllipsisMode) {
                        ForEach(SuggestionEllipsisMode.allCases, id: \.self) { mode in
                            Text(mode.localizedName).tag(mode)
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
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: 400)
        .fixedSize()
    }
}

private struct LaunchModesSettingsPane: View {
    @Bindable private var settings = AppSettings.shared

    var body: some View {
        Form {
            Section {
                modeToggle(
                    label: "Application",
                    description: "Launch apps by name from /Applications and ~/Applications. Supports lowercase no-whitespace matching, eg. 'appstore' will open 'App Store.app'",
                    isOn: $settings.appModeEnabled
                )
                modeToggle(
                    label: "File",
                    description: "Open files. Paths must be absolute (starting with / or ~)",
                    isOn: $settings.fileModeEnabled
                )
                modeToggle(
                    label: "Directory",
                    description: "Open folders. Paths must be absolute (starting with / or ~)",
                    isOn: $settings.directoryModeEnabled
                )
                modeToggle(
                    label: "URL",
                    description: "Open HTTP/HTTPS/FTP links in the default browser",
                    isOn: $settings.urlModeEnabled
                )
                modeToggle(
                    label: "Shell",
                    description: "Execute arbitrary shell commands via /bin/zsh",
                    isOn: $settings.shellModeEnabled
                )
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: 400)
        .fixedSize()
    }
}

private struct AliasesSettingsPane: View {
    @Bindable private var settings = AppSettings.shared

    var body: some View {
        AliasesTableView(aliases: $settings.aliases)
            .padding()
            .frame(width: 800)
            .fixedSize(horizontal: true, vertical: false)
    }
}

private func numericRow(_ label: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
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

private func modeToggle(label: String, description: String, isOn: Binding<Bool>) -> some View {
    Toggle(isOn: isOn) {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
            Text(description)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private func clamped(_ value: Binding<Int>, to range: ClosedRange<Int>) -> Binding<Int> {
    Binding(
        get: { value.wrappedValue },
        set: { value.wrappedValue = $0.clamped(to: range) }
    )
}

#Preview {
    SettingsView()
}
