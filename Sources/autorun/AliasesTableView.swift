import SwiftUI

struct AliasesTableView: View {
    @Binding var aliases: [CommandAlias]
    @State private var selectedID: UUID?

    var body: some View {
        VStack(spacing: 0) {
            List(selection: $selectedID) {
                ForEach($aliases) { $alias in
                    HStack(spacing: 6) {
                        TextField("Alias", text: $alias.alias)
                            .frame(maxWidth: .infinity)
                        Image(systemName: "arrow.right")
                            .foregroundStyle(.secondary)
                            .imageScale(.small)
                        TextField("Target", text: $alias.target)
                            .frame(maxWidth: .infinity)
                    }
                    .tag($alias.wrappedValue.id)
                }
            }
            .listStyle(.plain)
            .frame(minHeight: 80)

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
            .disabled(selectedID == nil)

            Spacer()
        }
        .padding(.leading, 2)
        .frame(height: 28)
        .background(.bar)
    }

    private func addAlias() {
        let newAlias = CommandAlias(alias: "", target: "")
        aliases.append(newAlias)
        selectedID = newAlias.id
    }

    private func deleteSelected() {
        guard let id = selectedID else { return }
        aliases.removeAll { $0.id == id }
        selectedID = nil
    }
}
