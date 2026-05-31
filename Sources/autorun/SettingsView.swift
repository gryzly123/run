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

    var body: some View {
        Form {
            Section("General") {
                Toggle("Launch at login", isOn: $settings.launchOnLogin)
                Toggle("Pre-fill last command", isOn: $settings.prefillLastCommand)
                historyLimitRow
            }
            Section("Appearance") {
                Picker("Mode", selection: $settings.appearanceMode) {
                    ForEach(AppearanceMode.allCases, id: \.self) { mode in
                        Text(mode.localizedName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                vibrancyToggle
                visibleSuggestionLimitRow
                Toggle("Bold suggestion completion", isOn: $settings.boldSuggestionCompletion)
                Picker("Ellipsizing", selection: $settings.suggestionEllipsisMode) {
                    ForEach(SuggestionEllipsisMode.allCases, id: \.self) { mode in
                        Text(mode.localizedName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }
            Section("Aliases") {
                AliasesTableView(aliases: $settings.aliases)
            }
            Section("Launch Modes") {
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
        .frame(width: 400)
        .fixedSize()
        .preferredColorScheme(settings.appearanceMode.resolvedColorScheme)
        .background(SettingsCloseValidator())
    }

    private var vibrancyToggle: some View {
        Toggle("Vibrancy", isOn: $settings.vibrancyEnabled)
    }

    private var historyLimitRow: some View {
        HStack {
            Text("Command history")
            Spacer()
            TextField("", value: clampedHistoryLimit, format: .number)
                .frame(width: 56)
                .multilineTextAlignment(.trailing)
            Stepper("", value: clampedHistoryLimit, in: 0...999)
                .labelsHidden()
        }
    }

    private var visibleSuggestionLimitRow: some View {
        HStack {
            Text("Visible suggestions")
            Spacer()
            TextField("", value: clampedVisibleSuggestionLimit, format: .number)
                .frame(width: 56)
                .multilineTextAlignment(.trailing)
            Stepper("", value: clampedVisibleSuggestionLimit, in: 3...20)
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

    private var clampedHistoryLimit: Binding<Int> {
        Binding(
            get: { settings.historyLimit },
            set: { settings.historyLimit = min(max($0, 0), 999) }
        )
    }

    private var clampedVisibleSuggestionLimit: Binding<Int> {
        Binding(
            get: { settings.visibleSuggestionLimit },
            set: { settings.visibleSuggestionLimit = min(max($0, 3), 20) }
        )
    }
}

#Preview {
    SettingsView()
}
