import AppKit
import SwiftUI

final class SettingsWindowController: NSWindowController {

    static func makeAndShow() -> SettingsWindowController {
        let controller = SettingsWindowController()
        NSApp.activate(ignoringOtherApps: true)
        controller.showWindow(nil)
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
        window.contentView = hostingView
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
        AppSettings.shared.aliases.removeAll(where: \.isFullyEmpty)

        guard AppSettings.shared.aliases.contains(where: \.isIncomplete) else { return true }

        let alert = NSAlert()
        alert.messageText = "Some aliases are incomplete and will not be saved when this window closes."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Close")
        alert.addButton(withTitle: "Cancel")

        alert.beginSheetModal(for: sender) { response in
            if response == .alertFirstButtonReturn {
                AppSettings.shared.aliases.removeAll(where: \.isIncomplete)
                sender.close()
            }
        }

        return false
    }
}
