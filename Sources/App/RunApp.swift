import AppKit
import SwiftUI

@main
struct RunApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("Run", systemImage: "macwindow.badge.plus") {
            ShowRunWindowMenuItem(action: appDelegate.showRunWindow)

            SettingsLink {
                Label("Settings", systemImage: "gear")
            }

            Divider()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Label("Quit", systemImage: "xmark.rectangle")
            }
        }

        Settings {
            SettingsView()
        }
    }
}

/// The "Show" menu item, labelled with the global shortcut currently set in the settings.
private struct ShowRunWindowMenuItem: View {
    let action: () -> Void
    private var settings = AppSettings.shared

    init(action: @escaping () -> Void) {
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Label("Show", systemImage: "macwindow.badge.plus")
        }
        .keyboardShortcut(settings.hotKey.keyEquivalent, modifiers: settings.hotKey.eventModifiers)
    }
}
