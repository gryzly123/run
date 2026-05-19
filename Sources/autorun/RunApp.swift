import AppKit
import SwiftUI

@main
struct RunApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Settings scene gives us: dock icon, standard app menu (Cmd-Q, About...),
        // and SwiftUI preview support — without creating any automatic window.
        Settings {
            EmptyView()
        }
        .commandsRemoved()
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    NSApp.sendAction(#selector(AppDelegate.openSettings), to: nil, from: nil)
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}
