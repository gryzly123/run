import AppKit
import SwiftUI

@main
struct RunApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("Run", systemImage: "macwindow.badge.plus") {
            Button {
                appDelegate.showRunWindow()
            } label: {
                Label("Show", systemImage: "macwindow.badge.plus")
            }
            .keyboardShortcut(RunHotKey.key, modifiers: RunHotKey.modifiers)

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
