import AppKit
import Carbon

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: RunWindowController?
    private var settingsWindowController: SettingsWindowController?
    private var hotKeyRef: EventHotKeyRef?
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        registerGlobalHotKey()
        showRunWindow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showRunWindow()
        return true
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "macwindow.badge.plus", accessibilityDescription: "Run")
        }

        let showItem = NSMenuItem(title: "Show", action: #selector(showRunWindow), keyEquivalent: "r")
        showItem.keyEquivalentModifierMask = .control
        showItem.image = NSImage(systemSymbolName: "macwindow.badge.plus", accessibilityDescription: nil)

        let menu = NSMenu()
        menu.addItem(showItem)
        menu.addItem(withTitle: "Settings", action: #selector(openSettings), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        item.menu = menu

        statusItem = item
    }

    @objc func showRunWindow() {
        if let existing = windowController, existing.window?.isVisible == true {
            bringToFront(existing.window)
            existing.focusInput()
            return
        }
        windowController = RunWindowController.makeAndShow()
    }

    @objc func openSettings() {
        if let existing = settingsWindowController, existing.window?.isVisible == true {
            bringToFront(existing.window)
            return
        }
        settingsWindowController = SettingsWindowController.makeAndShow()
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
