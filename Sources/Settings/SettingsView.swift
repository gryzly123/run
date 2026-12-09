import RunCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var selectedTab = 0
    /// The aliases as edited, incomplete rows included; the complete ones are saved as they change.
    @State private var aliasDraft: [CommandAlias] = []

    var body: some View {
        TabView(selection: $selectedTab) {
            GeneralSettingsPane()
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(0)

            AppearanceSettingsPane()
                .tabItem { Label("Appearance", systemImage: "paintbrush") }
                .tag(1)

            SuggestionsSettingsPane()
                .tabItem { Label("Suggestions", systemImage: "text.magnifyingglass") }
                .tag(2)

            LaunchModesSettingsPane()
                .tabItem { Label("Launch Modes", systemImage: "bolt") }
                .tag(3)

            AliasesTableView(aliases: $aliasDraft)
                .padding()
                .frame(width: 800)
                .fixedSize()
                .tabItem { Label("Aliases", systemImage: "list.bullet.rectangle.portrait") }
                .tag(4)
        }
        .background(SettingsWindowConfigurator(
            appearance: environment.settings.appearanceMode.nsAppearance,
            aliasDraft: $aliasDraft
        ))
        .onAppear { aliasDraft = environment.settings.aliases }
        .onChange(of: aliasDraft) { _, draft in
            environment.settings.aliases = draft.filter(\.isValid)
        }
    }
}

#Preview {
    SettingsView()
        .environment(AppEnvironment.isolated())
}
