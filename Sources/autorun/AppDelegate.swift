import AppKit
import Carbon

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: RunWindowController?
    private var settingsWindowController: SettingsWindowController?
    private var hotKeyRef: EventHotKeyRef?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        registerGlobalHotKey()
        showRunWindow()
    }

    func showRunWindow() {
        if let existing = windowController, existing.window?.isVisible == true {
            NSApp.activate(ignoringOtherApps: true)
            existing.window?.makeKeyAndOrderFront(nil)
            existing.focusInput()
            return
        }
        windowController = RunWindowController.makeAndShow()
    }


    @objc func openSettings() {
        if let existing = settingsWindowController, existing.window?.isVisible == true {
            NSApp.activate(ignoringOtherApps: true)
            existing.window?.makeKeyAndOrderFront(nil)
            return
        }
        settingsWindowController = SettingsWindowController.makeAndShow()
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
