import AppKit
import SwiftUI

/// Places a `CommandFieldView` created and driven by its owner in a SwiftUI layout, keeping its configuration current.
struct RunCommandField: NSViewRepresentable {
    let field: CommandFieldView
    let configuration: CommandFieldView.Configuration

    func makeNSView(context: Context) -> CommandFieldView {
        field.configure(configuration)
        return field
    }

    func updateNSView(_ view: CommandFieldView, context: Context) {
        view.configure(configuration)
    }
}
