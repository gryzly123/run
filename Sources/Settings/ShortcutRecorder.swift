import AppKit
import Carbon
import SwiftUI

/// A button showing `hotKey`; clicking it records the next shortcut pressed on the keyboard.
/// Escape, clicking again, or leaving the window cancels the recording.
struct ShortcutRecorder: View {
    @Binding var hotKey: HotKey
    /// True while waiting for a shortcut. The owner should suspend the global hot key meanwhile,
    /// or pressing the current shortcut would trigger it instead of being recorded.
    @Binding var isRecording: Bool

    @State private var keyDownMonitor: Any?

    var body: some View {
        Button(action: toggleRecording) {
            Text(verbatim: isRecording
                ? String(localized: "Type shortcut…", comment: "Shown on the shortcut button while it waits for a key combination")
                : hotKey.displayString)
                .frame(minWidth: 96)
        }
        .onDisappear(perform: stopRecording)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            stopRecording()
        }
    }

    private func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        guard keyDownMonitor == nil else { return }
        isRecording = true
        // Swallows every key press while recording, so that shortcuts like ⌘W reach the recorder and not the menus.
        keyDownMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handleKeyDown(event)
            return nil
        }
    }

    private func stopRecording() {
        if let keyDownMonitor {
            NSEvent.removeMonitor(keyDownMonitor)
        }
        keyDownMonitor = nil
        if isRecording {
            isRecording = false
        }
    }

    private func handleKeyDown(_ event: NSEvent) {
        let heldModifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if Int(event.keyCode) == kVK_Escape, heldModifiers.isEmpty {
            stopRecording()
        } else if let recordedHotKey = HotKey(event: event) {
            hotKey = recordedHotKey
            stopRecording()
        } else {
            NSSound.beep()
        }
    }
}
