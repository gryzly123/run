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
        let hostingController = NSHostingController(rootView: SettingsView())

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
        window.contentViewController = hostingController
        window.center()

        super.init(window: window)
    }

    required init?(coder: NSCoder) { nil }
}
