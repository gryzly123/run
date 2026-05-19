import AppKit
import SwiftUI

final class SettingsWindowController: NSWindowController {

    static func makeAndShow() -> SettingsWindowController {
        let controller = SettingsWindowController()
        NSApp.activate(ignoringOtherApps: true)
        controller.showWindow(nil)
        controller.window?.makeKeyAndOrderFront(nil)
        return controller
    }

    init() {
        let window = NSWindow(
            contentRect: .zero,
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Settings"
        window.isReleasedWhenClosed = false
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.center()

        super.init(window: window)
        window.delegate = self

        let hostingView = NSHostingView(rootView: SettingsView())
        hostingView.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(hostingView)
        NSLayoutConstraint.activate([
            hostingView.topAnchor.constraint(equalTo: container.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            hostingView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
        ])
        window.contentView = container
        window.setContentSize(hostingView.fittingSize)

        applyWindowStyle()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applyWindowStyle),
            name: AppSettings.appearanceSettingsChanged,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func applyWindowStyle() {
        window?.appearance = AppSettings.shared.appearanceMode.nsAppearance
    }

    required init?(coder: NSCoder) { nil }
}

extension SettingsWindowController: NSWindowDelegate {
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        removeFullyEmptyAliases()

        let incomplete = AppSettings.shared.aliases.filter {
            $0.alias.trimmingCharacters(in: .whitespaces).isEmpty !=
            $0.target.trimmingCharacters(in: .whitespaces).isEmpty
        }

        guard !incomplete.isEmpty else { return true }

        let alert = NSAlert()
        alert.messageText = "Some aliases are incomplete and will not be saved when this window closes."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Close")
        alert.addButton(withTitle: "Cancel")

        alert.beginSheetModal(for: sender) { [weak self] response in
            if response == .alertFirstButtonReturn {
                self?.removeIncompleteAliases()
                sender.close()
            }
        }

        return false
    }

    private func removeFullyEmptyAliases() {
        AppSettings.shared.aliases.removeAll {
            $0.alias.trimmingCharacters(in: .whitespaces).isEmpty &&
            $0.target.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }

    private func removeIncompleteAliases() {
        AppSettings.shared.aliases.removeAll {
            $0.alias.trimmingCharacters(in: .whitespaces).isEmpty ||
            $0.target.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }
}
