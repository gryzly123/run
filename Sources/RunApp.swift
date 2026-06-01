import AppKit
import SwiftUI

@main
struct RunApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("Run", systemImage: "macwindow.badge.plus") {
            Button("Show") {
                appDelegate.showRunWindow()
            }
            .keyboardShortcut("r", modifiers: .control)

            SettingsLink {
                Text("Settings")
            }

            Divider()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        }

        Settings {
            SettingsView()
        }
    }
}
