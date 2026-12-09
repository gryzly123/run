import AppKit
import SwiftUI

struct GeneralSettingsPane: View {
    @Environment(AppEnvironment.self) private var environment
    private var settings: AppSettings { environment.settings }

    var body: some View {
        @Bindable var settings = self.settings
        Form {
            Section {
                Toggle("Launch at login", isOn: $settings.launchOnLogin)
                Toggle(isOn: $settings.prefillLastCommand) {
                    DescribedLabel("Pre-fill last command", description: "Show last command instead of an empty prompt when the Run dialog is opened.")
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
                    DescribedLabel(
                        "Language",
                        description: settings.languageCode != settings.languageCodeAtLaunch ? "Takes effect after Run is relaunched." : nil
                    )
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
                        DescribedLabel(
                            "Global shortcut",
                            description: "Shows the Run dialog from any app. Click the shortcut and press a new key combination to change it; Escape cancels."
                        )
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
        .settingsPaneLayout()
    }
}

private extension GeneralSettingsPane {
    /// The language's name in that language, such as "Polski", so it can be found whatever the current language is.
    static func nativeName(ofLanguage code: String) -> String {
        let locale = Locale(identifier: code)
        return locale.localizedString(forIdentifier: code)?.capitalized(with: locale) ?? code
    }
}
