import AppKit
import SwiftUI
import RunCore

struct RunView: View {
    @Bindable var proxy: RunViewProxy
    let history: HistoryStore
    let titleBarHeight: CGFloat
    var onRun: (_ command: String, _ launchingNewAppInstance: Bool) -> Void
    var onCancel: () -> Void
    var onBrowse: () -> Void
    var onContentHeightChange: (CGFloat) -> Void

    private var settings: AppSettings { .shared }
    private static let buttonLabelWidth: CGFloat = 50
    private static let openLabelWidth: CGFloat = 44
    private static let openRowSpacing: CGFloat = 8

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if settings.showCueText {
                descriptionText
            }
            VStack(alignment: .leading, spacing: 4) {
                openRow
                if settings.showExpansionSummary {
                    ExpansionSummaryLabel(proxy: proxy)
                        .padding(.leading, Self.openLabelWidth + Self.openRowSpacing)
                }
            }
            .zIndex(1)
            if settings.showButtons {
                Divider()
                buttonRow
            }
        }
        .padding(EdgeInsets(top: titleBarHeight + topPadding, leading: 16, bottom: bottomPadding, trailing: 16))
        .onGeometryChange(for: CGFloat.self) { geometry in
            geometry.size.height
        } action: { contentHeight in
            onContentHeightChange(contentHeight)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var topPadding: CGFloat {
        settings.showCueText ? 10 : 16
    }

    private var bottomPadding: CGFloat {
        settings.showButtons ? 12 : 16
    }

    private var descriptionText: some View {
        HStack(alignment: .center, spacing: 8) {
            if settings.showCueIcon {
                runIcon
            }
            Text("Type the name of a program, folder, document, or Internet resource, and macOS will open it for you.")
                .font(.system(size: 12))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var runIcon: some View {
        let size = settings.iconSize
        switch settings.cueIconMode {
        case .window, .terminal:
            if let name = settings.cueIconMode.systemImageName {
                Image(systemName: name)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.primary)
                    .frame(width: size, height: size)
            }
        case .app:
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        case .custom:
            if let data = settings.customCueIconData,
               let nsImage = NSImage(data: data) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
            }
        }
    }

    private var openRow: some View {
        HStack(spacing: Self.openRowSpacing) {
            Text("Open:")
                .font(.system(size: 13))
                .frame(width: Self.openLabelWidth, alignment: .trailing)

            RunCommandField(
                text: $proxy.command,
                configuration: commandFieldConfiguration,
                focusTrigger: proxy.focusTrigger,
                onRemoveHistory: history.remove,
                onPreviewTextChange: proxy.setPreviewCommand,
                onSuggestionListVisibilityChange: proxy.setSuggestionListVisible,
                onSubmit: runCommand,
                onCancel: onCancel
            )
            .frame(height: 22)
            .zIndex(1)
        }
        .zIndex(1)
    }

    private var commandFieldConfiguration: CommandFieldView.Configuration {
        CommandFieldView.Configuration(
            history: history.newestFirstEntries,
            visibleSuggestionLimit: settings.visibleSuggestionLimit,
            boldSuggestionCompletion: settings.boldSuggestionCompletion,
            suggestionEllipsisMode: settings.suggestionEllipsisMode,
            fileModeEnabled: settings.fileModeEnabled,
            directoryModeEnabled: settings.directoryModeEnabled,
            hiddenFileSuggestionMode: settings.hiddenFileSuggestionMode
        )
    }

    private var buttonRow: some View {
        HStack(spacing: 8) {
            SettingsLink {
                Image(systemName: "gear")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help("Settings")
            Spacer()
            OKButton(proxy: proxy, labelWidth: Self.buttonLabelWidth, action: runCommand)
            Button {
                onCancel()
            } label: {
                Text("Cancel").frame(width: Self.buttonLabelWidth)
            }
            .keyboardShortcut(.cancelAction)
            .controlSize(.regular)
            Button {
                onBrowse()
            } label: {
                Text("Browse").frame(width: Self.buttonLabelWidth)
            }
            .controlSize(.regular)
        }
    }

    private func runCommand() {
        let visibleCommand = proxy.visibleCommand
        let trimmed = visibleCommand.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        proxy.command = visibleCommand
        let modifierFlags = NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags
        onRun(trimmed, modifierFlags.contains(.shift))
    }
}

/// The default button, observing Shift on its own so that modifier changes don't re-render the command field.
private struct OKButton: View {
    let proxy: RunViewProxy
    let labelWidth: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if proxy.isShiftHeld {
                    Image(systemName: "plus.rectangle.on.rectangle")
                }
                Text("OK")
            }
            .frame(width: labelWidth)
        }
        .keyboardShortcut(.defaultAction)
        .controlSize(.regular)
        .help("Hold Shift to launch a new instance of an app")
        .accessibilityIdentifier(UITestingContract.okButtonIdentifier)
        .accessibilityValue(proxy.isShiftHeld ? UITestingContract.okButtonNewInstanceValue : "")
    }
}

/// What the command will open, observing it on its own so that typing doesn't re-render the command field.
private struct ExpansionSummaryLabel: View {
    let proxy: RunViewProxy

    var body: some View {
        Text(CommandResolver.live().expansionSummary(of: proxy.commandToSummarize) ?? " ")
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier(UITestingContract.expansionSummaryIdentifier)
    }
}

#Preview {
    @Previewable @State var proxy = RunViewProxy()
    RunView(
        proxy: proxy,
        history: HistoryStore.shared,
        titleBarHeight: 28,
        onRun: { _, _ in },
        onCancel: { },
        onBrowse: { },
        onContentHeightChange: { _ in }
    )
    .frame(width: 420)
}
