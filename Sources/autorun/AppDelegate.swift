import AppKit
import Carbon

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: RunWindowController?
    private var hotKeyRef: EventHotKeyRef?

    func applicationDidFinishLaunching(_ notification: Notification) {
        registerGlobalHotKey()
        showRunWindow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showRunWindow()
        return true
    }

    @objc func showRunWindow() {
        if let existing = windowController, existing.window?.isVisible == true {
            bringToFront(existing.window)
            existing.focusInput()
            return
        }
        windowController = RunWindowController.makeAndShow { [weak self] in
            self?.windowController = nil
        }
    }

    private func bringToFront(_ window: NSWindow?) {
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    private func registerGlobalHotKey() {
        var hotKeyID = EventHotKeyID()
        hotKeyID.signature = OSType(0x5255_4E21) // 'RUN!'
        hotKeyID.id = 1

        let keyCode: UInt32 = 15           // kVK_ANSI_R
        let modifiers: UInt32 = UInt32(controlKey)

        let eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        InstallEventHandler(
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

        RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
    }
}
