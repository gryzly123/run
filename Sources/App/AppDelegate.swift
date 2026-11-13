import AppKit
import Carbon
import OSLog
import SwiftUI

/// The global shortcut that shows the Run window: registered with Carbon, and shown next to the menu bar item.
enum RunHotKey {
    static let key: KeyEquivalent = "r"
    static let modifiers: SwiftUI.EventModifiers = .control
    static let carbonKeyCode = UInt32(kVK_ANSI_R)
    static let carbonModifiers = UInt32(controlKey)
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: RunWindowController?
    private var hotKeyRef: EventHotKeyRef?
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Run", category: "HotKey")

    func applicationDidFinishLaunching(_ notification: Notification) {
        switch LaunchMode.current {
        case .normal:
            registerGlobalHotKey()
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

    private func registerGlobalHotKey() {
        var hotKeyID = EventHotKeyID()
        hotKeyID.signature = OSType(0x5255_4E21) // 'RUN!'
        hotKeyID.id = 1

        let eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData -> OSStatus in
                guard let userData = userData else { return OSStatus(eventNotHandledErr) }
                let delegate = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async { delegate.showRunWindow() }
                return noErr
            },
            1,
            [eventSpec],
            Unmanaged.passUnretained(self).toOpaque(),
            nil
        )

        guard handlerStatus == noErr else {
            Self.logger.error("Installing the hotkey handler failed with OSStatus \(handlerStatus)")
            return
        }

        let registrationStatus = RegisterEventHotKey(
            RunHotKey.carbonKeyCode,
            RunHotKey.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if registrationStatus != noErr {
            Self.logger.error("Registering the global hotkey failed with OSStatus \(registrationStatus); another app may already use it")
        }
    }
}
