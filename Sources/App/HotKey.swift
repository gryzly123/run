import AppKit
import Carbon
import OSLog
import SwiftUI

/// A global keyboard shortcut: a key plus modifiers, in the form Carbon registers it.
struct HotKey: Codable, Equatable {
    /// Virtual key code (`kVK_…`): the key's position, independent of the keyboard layout.
    var keyCode: UInt32
    /// Carbon modifier mask (`cmdKey`, `optionKey`, `controlKey`, `shiftKey`).
    var carbonModifiers: UInt32
    /// What the key types without modifiers; function and arrow keys use AppKit's private-use characters.
    /// Menus need this to show the shortcut.
    var keyCharacter: String

    static let `default` = HotKey(keyCode: UInt32(kVK_ANSI_R), carbonModifiers: UInt32(controlKey), keyCharacter: "r")
}

// MARK: - Recording

extension HotKey {
    /// The shortcut pressed in `event`, or `nil` when it can't serve as a global shortcut.
    init?(event: NSEvent) {
        guard event.type == .keyDown else { return nil }
        self.init(
            keyCode: event.keyCode,
            modifierFlags: event.modifierFlags,
            unmodifiedCharacters: event.characters(byApplyingModifiers: [])
        )
    }

    /// `nil` unless the key is combined with Command, Control or Option, or is a function key:
    /// anything else would hijack ordinary typing in every app.
    init?(keyCode: UInt16, modifierFlags: NSEvent.ModifierFlags, unmodifiedCharacters: String?) {
        guard let character = unmodifiedCharacters?.first else { return nil }
        let hasCommandModifier = !modifierFlags.isDisjoint(with: [.command, .control, .option])
        guard hasCommandModifier || Self.functionKeyNumbers[Int(keyCode)] != nil else { return nil }

        self.init(
            keyCode: UInt32(keyCode),
            carbonModifiers: Self.carbonModifiers(from: modifierFlags),
            keyCharacter: String(character).lowercased()
        )
    }

    /// One modifier key as AppKit, Carbon and SwiftUI each represent it, and the symbol macOS shows for it.
    private struct Modifier {
        let flag: NSEvent.ModifierFlags
        let carbonMask: Int
        let swiftUI: SwiftUI.EventModifiers
        let symbol: String
    }

    /// In the order macOS displays them.
    private static let modifiers = [
        Modifier(flag: .control, carbonMask: controlKey, swiftUI: .control, symbol: "⌃"),
        Modifier(flag: .option, carbonMask: optionKey, swiftUI: .option, symbol: "⌥"),
        Modifier(flag: .shift, carbonMask: shiftKey, swiftUI: .shift, symbol: "⇧"),
        Modifier(flag: .command, carbonMask: cmdKey, swiftUI: .command, symbol: "⌘"),
    ]

    private static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        modifiers
            .filter { flags.contains($0.flag) }
            .reduce(0) { $0 | UInt32($1.carbonMask) }
    }

    private var heldModifiers: [Modifier] {
        Self.modifiers.filter { carbonModifiers & UInt32($0.carbonMask) != 0 }
    }
}

// MARK: - Display

extension HotKey {
    /// The shortcut the way macOS writes it, for example "⌃R" or "⌥⌘Space".
    var displayString: String {
        heldModifiers.map(\.symbol).joined() + keyLabel
    }

    /// For `View.keyboardShortcut`, which is how a menu item shows the shortcut.
    var keyEquivalent: KeyEquivalent {
        KeyEquivalent(keyCharacter.first ?? "r")
    }

    var eventModifiers: SwiftUI.EventModifiers {
        heldModifiers.reduce(into: []) { $0.insert($1.swiftUI) }
    }

    private var keyLabel: String {
        if let functionKeyNumber = Self.functionKeyNumbers[Int(keyCode)] {
            return "F\(functionKeyNumber)"
        }
        if Int(keyCode) == kVK_Space {
            return String(localized: "Space", comment: "Name of the space bar in a keyboard shortcut, as in ⌥Space")
        }
        return Self.specialKeyLabels[Int(keyCode)] ?? keyCharacter.uppercased()
    }

    private static let functionKeyNumbers: [Int: Int] = [
        kVK_F1: 1, kVK_F2: 2, kVK_F3: 3, kVK_F4: 4, kVK_F5: 5, kVK_F6: 6, kVK_F7: 7, kVK_F8: 8,
        kVK_F9: 9, kVK_F10: 10, kVK_F11: 11, kVK_F12: 12, kVK_F13: 13, kVK_F14: 14, kVK_F15: 15,
        kVK_F16: 16, kVK_F17: 17, kVK_F18: 18, kVK_F19: 19, kVK_F20: 20,
    ]

    private static let specialKeyLabels: [Int: String] = [
        kVK_Return: "↩",
        kVK_ANSI_KeypadEnter: "⌅",
        kVK_Tab: "⇥",
        kVK_Delete: "⌫",
        kVK_ForwardDelete: "⌦",
        kVK_Escape: "⎋",
        kVK_LeftArrow: "←",
        kVK_RightArrow: "→",
        kVK_UpArrow: "↑",
        kVK_DownArrow: "↓",
        kVK_Home: "↖",
        kVK_End: "↘",
        kVK_PageUp: "⇞",
        kVK_PageDown: "⇟",
    ]
}

// MARK: - Registration

/// Registers one system-wide hot key with Carbon and calls `onPress` on the main queue when it is pressed.
final class GlobalHotKeyRegistrar {
    private let onPress: () -> Void
    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRef: EventHotKeyRef?
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Run", category: "HotKey")

    init(onPress: @escaping () -> Void) {
        self.onPress = onPress
    }

    deinit {
        unregister()
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }

    /// Replaces the registered hot key with `hotKey`.
    /// Returns `false` when the system refuses it, typically because another app already registered the same shortcut.
    @discardableResult
    func register(_ hotKey: HotKey) -> Bool {
        unregister()
        guard installEventHandlerIfNeeded() else { return false }

        let hotKeyID = EventHotKeyID(signature: OSType(0x5255_4E21) /* 'RUN!' */, id: 1)
        let status = RegisterEventHotKey(
            hotKey.keyCode,
            hotKey.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if status != noErr {
            Self.logger.error("Registering the global hotkey failed with OSStatus \(status); another app may already use it")
            hotKeyRef = nil
        }
        return status == noErr
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        hotKeyRef = nil
    }

    private func installEventHandlerIfNeeded() -> Bool {
        guard eventHandlerRef == nil else { return true }

        let eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData -> OSStatus in
                guard let userData else { return OSStatus(eventNotHandledErr) }
                let registrar = Unmanaged<GlobalHotKeyRegistrar>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async { registrar.onPress() }
                return noErr
            },
            1,
            [eventSpec],
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )
        if status != noErr {
            Self.logger.error("Installing the hotkey handler failed with OSStatus \(status)")
        }
        return status == noErr
    }
}
