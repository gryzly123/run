import SwiftUI
import RunCore

struct AliasesTableView: View {
    @Binding var aliases: [CommandAlias]
    @State private var selectedID: Set<UUID> = []

    var body: some View {
        VStack(spacing: 0) {
            Table($aliases, selection: $selectedID) {
                TableColumn("Regex") { $alias in
                    Toggle("Regex", isOn: $alias.isRegex)
                        .toggleStyle(.checkbox)
                        .labelsHidden()
                        .help("Match the alias as a regular expression against the whole input. Use {1}, {2}, … in the target for captured groups.")
                }
                .width(44)
                TableColumn("Alias") { $alias in
                    TextField("", text: $alias.alias)
                }
                .width(ideal: 200)
                TableColumn("Target") { $alias in
                    TextField("", text: $alias.target)
                }
                .width(ideal: 580)
            }
            .frame(minHeight: 80, maxHeight: 380)

            Divider()

            bottomToolbar
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color(NSColor.separatorColor), lineWidth: 0.5)
        )
    }

    private var bottomToolbar: some View {
        HStack(spacing: 0) {
            Button(action: addAlias) {
                Image(systemName: "plus")
                    .frame(width: 26, height: 22)
            }
            .buttonStyle(.borderless)

            Divider()
                .frame(height: 14)
                .padding(.vertical, 4)

            Button(action: deleteSelected) {
                Image(systemName: "minus")
                    .frame(width: 26, height: 22)
            }
            .buttonStyle(.borderless)
            .disabled(selectedID.isEmpty)

            Spacer()
        }
        .padding(.leading, 2)
        .frame(height: 28)
        .background(.bar)
    }

    private func addAlias() {
        let newAlias = CommandAlias(alias: "", target: "")
        aliases.append(newAlias)
        selectedID = [newAlias.id]
    }

    private func deleteSelected() {
        aliases.removeAll { selectedID.contains($0.id) }
        selectedID = []
    }
}
