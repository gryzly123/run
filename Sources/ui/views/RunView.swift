import AppKit
import SwiftUI
import RunCore

private struct VibrancyBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

struct RunView: View {
    @Bindable var proxy: RunViewProxy
    let history: HistoryStore
    var onRun: (String) -> Void
    var onCancel: () -> Void
    var onBrowse: () -> Void

    private var settings: AppSettings { .shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if settings.showCueText {
                descriptionText
            }
            openRow
            if settings.showButtons {
                Divider()
                buttonRow
            }
        }
        .padding(EdgeInsets(top: 16, leading: 16, bottom: 12, trailing: 16))
        .background(settings.vibrancyEnabled ? AnyView(VibrancyBackground()) : AnyView(EmptyView()))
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
        switch settings.menuBarIconMode {
        case .window, .terminal:
            if let name = settings.menuBarIconMode.systemImageName {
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
            if let data = settings.customMenuBarIconData,
               let nsImage = NSImage(data: data) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
            }
        }
    }

    private var openRow: some View {
        HStack(spacing: 8) {
            Text("Open:")
                .font(.system(size: 13))
                .frame(width: 44, alignment: .trailing)

            RunCommandField(
                text: $proxy.command,
                configuration: commandFieldConfiguration,
                focusTrigger: proxy.focusTrigger,
                onRemoveHistory: history.remove,
                onPreviewTextChange: proxy.setPreviewCommand,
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
            Button("OK") { runCommand() }
                .keyboardShortcut(.defaultAction)
                .controlSize(.regular)
            Button("Cancel") { onCancel() }
                .keyboardShortcut(.cancelAction)
                .controlSize(.regular)
            Button("Browse…") { onBrowse() }
                .controlSize(.regular)
        }
    }

    private func runCommand() {
        let visibleCommand = proxy.visibleCommand
        let trimmed = visibleCommand.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        proxy.command = visibleCommand
        onRun(trimmed)
    }
}

#Preview {
    @Previewable @State var proxy = RunViewProxy()
    RunView(
        proxy: proxy,
        history: HistoryStore.shared,
        onRun: { _ in },
        onCancel: { },
        onBrowse: { }
    )
    .frame(width: 420)
}
