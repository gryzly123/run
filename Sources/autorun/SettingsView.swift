import SwiftUI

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
