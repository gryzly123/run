import AppKit
import RunCore
import SwiftUI

/// Gives the settings window the chosen appearance, and warns before it closes while the alias draft has
/// incomplete rows, which aren't saved.
struct SettingsWindowConfigurator: NSViewRepresentable {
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
