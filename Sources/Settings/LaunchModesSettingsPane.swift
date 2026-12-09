import RunCore
import SwiftUI

struct LaunchModesSettingsPane: View {
    @Environment(AppEnvironment.self) private var environment
    private var settings: AppSettings { environment.settings }

    var body: some View {
        @Bindable var settings = self.settings
        Form {
            Section {
                Toggle(isOn: $settings.launchModes.contains(.files)) {
                    DescribedLabel("File", description: "Open files. Paths must be absolute (starting with / or ~)")
                }
                Toggle(isOn: $settings.launchModes.contains(.directories)) {
                    DescribedLabel("Directory", description: "Open folders. Paths must be absolute (starting with / or ~)")
                }
                Toggle(isOn: $settings.launchModes.contains(.apps)) {
                    DescribedLabel("Application", description: "Launch apps by name (from /Applications and ~/Applications). Supports lowercase no-whitespace matching, eg. 'appstore' will open 'App Store.app'")
                }
                Toggle(isOn: $settings.launchModes.contains(.urls)) {
                    DescribedLabel("URL", description: "Open HTTP/HTTPS/FTP links in the default browser. A bare hostname ending with '.app' is not opened, so that mistyped app names don't open webpages; add a protocol prefix, a port or a slash at the end to open it")
                }
            }
            // Everything here only works through app lookup, so it goes away with App mode instead of being grayed out.
            if settings.launchModes.contains(.apps) {
                Section("App mode settings") {
                    DescribedMenuPicker(
                        "Application names",
                        selection: $settings.appNameMatching,
                        name: \.localizedName,
                        description: \.localizedDescription
                    )
                    Toggle(isOn: $settings.launchModes.contains(.openWithSpecifiedApp)) {
                        DescribedLabel(
                            "Open with specified app",
                            description: settings.launchModes.allowsPaths
                                ? "If file or directory ends with @appname, it is opened with this app rather than the system default."
                                : "Opening a file or directory with @appname needs File or Directory mode enabled."
                        )
                    }
                    .disabled(!settings.launchModes.allowsPaths)
                }
            }
        }
        .settingsPaneLayout()
    }
}
