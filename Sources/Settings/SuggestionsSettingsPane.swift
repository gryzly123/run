import AppKit
import RunCore
import SwiftUI

struct SuggestionsSettingsPane: View {
    @Environment(AppEnvironment.self) private var environment
    private var settings: AppSettings { environment.settings }
    private var history: HistoryStore { environment.history }

    var body: some View {
        @Bindable var settings = self.settings
        Form {
            Section("Command history") {
                LabeledContent("Command history") {
                    NumberStepperField(value: $settings.historyLimit, range: AppSettings.historyLimitRange)
                }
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
                    NumberStepperField(value: $settings.visibleSuggestionLimit, range: AppSettings.visibleSuggestionLimitRange)
                } label: {
                    DescribedLabel("Visible suggestions", description: "Determines the number of suggestions that can be displayed without scrolling. Doesn't influence the total number of suggestions displayed.")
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
                    DescribedLabel("Ellipsizing", description: "If a suggestion cannot be fully displayed, determine which part of the text should be trimmed using the triple dot character.")
                }
            }
            Section("Hidden file suggestions") {
                Picker("", selection: $settings.hiddenFileSuggestionMode) {
                    Text("Show always").tag(HiddenFileSuggestionMode.always)
                    DescribedLabel("Show conditionally", description: "Hidden files and directories appear only when the dot character is typed into the command text field.")
                    .tag(HiddenFileSuggestionMode.conditional)
                    Text("Never show").tag(HiddenFileSuggestionMode.never)
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
            }
        }
        .settingsPaneLayout()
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
            DescribedLabel(label, description: description)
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
