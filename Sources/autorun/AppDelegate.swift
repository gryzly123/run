import AppKit
import Carbon

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: RunWindowController?
    private var hotKeyRef: EventHotKeyRef?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        registerGlobalHotKey()
        showRunWindow()
        // Replace SwiftUI's generated menus after it has had a chance to install them.
        DispatchQueue.main.async { self.setupMinimalMenuBar() }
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

    private func setupMinimalMenuBar() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)

        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu

        appMenu.addItem(NSMenuItem(
            title: "About Run",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        ))
        appMenu.addItem(.separator())

        let hideItem = NSMenuItem(
            title: "Hide Run",
            action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h"
        )
        appMenu.addItem(hideItem)

        let hideOthersItem = NSMenuItem(
            title: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthersItem.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthersItem)

        appMenu.addItem(NSMenuItem(
            title: "Show All",
            action: #selector(NSApplication.unhideAllApplications(_:)),
            keyEquivalent: ""
        ))
        appMenu.addItem(.separator())

        appMenu.addItem(NSMenuItem(
            title: "Quit Run",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        ))

        NSApp.mainMenu = mainMenu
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
