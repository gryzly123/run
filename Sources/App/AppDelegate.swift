import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: RunWindowController?
    private lazy var hotKeyRegistrar = GlobalHotKeyRegistrar { [weak self] in
        self?.showRunWindow()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        switch LaunchMode.current {
        case .normal:
            AppSettings.shared.onHotKeyChange = { [weak self] in
                self?.applyHotKeySettings()
            }
            applyHotKeySettings()
            showRunWindow()
        case .uiTesting:
            showRunWindow()
        case .hostingUnitTests:
            break
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showRunWindow()
        return true
    }

    @objc func showRunWindow() {
        if let existing = windowController, existing.window?.isVisible == true {
            existing.showAndFocus()
            return
        }
        windowController = RunWindowController.makeAndShow { [weak self] in
            self?.windowController = nil
        }
    }

    /// Registers the shortcut from the settings; while the user records a new one, none is registered,
    /// so that pressing the current shortcut reaches the recorder.
    private func applyHotKeySettings() {
        let settings = AppSettings.shared
        if settings.isRecordingHotKey {
            hotKeyRegistrar.unregister()
        } else {
            settings.hotKeyRegistrationFailed = !hotKeyRegistrar.register(settings.hotKey)
        }
    }
}
