import AppKit
import SwiftUI

@main
struct RunApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("Run", image: "MenuBarIcon") {
            ShowRunWindowMenuItem(settings: appDelegate.environment.settings, action: appDelegate.showRunWindow)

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
                .environment(appDelegate.environment)
        }
    }
}

/// The "Show" menu item, labelled with the global shortcut currently set in the settings.
private struct ShowRunWindowMenuItem: View {
    let settings: AppSettings
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Show", systemImage: "macwindow.badge.plus")
        }
        .keyboardShortcut(settings.hotKey.keyEquivalent, modifiers: settings.hotKey.eventModifiers)
    }
}
