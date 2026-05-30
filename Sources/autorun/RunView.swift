import AppKit
import SwiftUI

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
    @Binding var command: String

    let history: HistoryStore
    var onRun: (String) -> Void
    var onCancel: () -> Void
    var onBrowse: () -> Void
    var focusTrigger: Int

    private var settings: AppSettings { .shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            descriptionText
            openRow
            Divider()
            buttonRow
        }
        .padding(EdgeInsets(top: 16, leading: 16, bottom: 12, trailing: 16))
        .background(settings.vibrancyEnabled ? AnyView(VibrancyBackground()) : AnyView(EmptyView()))
    }

    private var descriptionText: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "macwindow.badge.plus")
                .font(.system(size: 30))
                .foregroundStyle(.primary)
            Text("Type the name of a program, folder, document, or Internet resource, and macOS will open it for you.")
                .font(.system(size: 12))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var openRow: some View {
        HStack(spacing: 8) {
            Text("Open:")
                .font(.system(size: 13))
                .frame(width: 44, alignment: .trailing)

            RunCommandField(
                text: $command,
                items: history.entries,
                visibleSuggestionLimit: settings.visibleSuggestionLimit,
                boldSuggestionCompletion: settings.boldSuggestionCompletion,
                suggestionEllipsisMode: settings.suggestionEllipsisMode,
                fileModeEnabled: settings.fileModeEnabled,
                directoryModeEnabled: settings.directoryModeEnabled,
                focusTrigger: focusTrigger,
                onRemoveHistory: history.remove,
                onSubmit: runCommand
            )
            .frame(height: 22)
            .zIndex(1)
        }
        .zIndex(1)
    }

    private var buttonRow: some View {
        HStack(spacing: 8) {
            Button {
                NSApp.sendAction(#selector(AppDelegate.openSettings), to: nil, from: nil)
            } label: {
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
            Button("Browse...") { onBrowse() }
                .controlSize(.regular)
        }
    }

    private func runCommand() {
        let trimmed = command.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        onRun(trimmed)
    }
}

#Preview {
    @Previewable @State var command = ""
    RunView(
        command: $command,
        history: HistoryStore.shared,
        onRun: { _ in },
        onCancel: { },
        onBrowse: { },
        focusTrigger: 0
    )
    .frame(width: 420)
}
