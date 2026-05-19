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

    @State private var comboBoxRef: NSComboBox?

    private var settings: AppSettings { .shared }

    private var glassEnabled: Bool { settings.opaqueWindowEnabled }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            descriptionText
            openRow
            Divider()
            buttonRow
        }
        .padding(EdgeInsets(top: 16, leading: 16, bottom: 12, trailing: 16))
        .background(glassEnabled ? AnyView(VibrancyBackground()) : AnyView(EmptyView()))
        .onChange(of: focusTrigger) { _, _ in
            focusComboBox()
        }
        .onAppear {
            focusComboBox()
        }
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

            ComboBoxView(
                text: $command,
                items: history.entries,
                onCommit: runCommand,
                onViewCreated: { ref in
                    comboBoxRef = ref
                    focusComboBox()
                }
            )
            .frame(height: 22)
        }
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

    private func focusComboBox() {
        guard let ref = comboBoxRef else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            ref.window?.makeFirstResponder(ref)
            ref.currentEditor()?.selectAll(nil)
        }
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
