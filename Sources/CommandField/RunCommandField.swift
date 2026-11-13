import AppKit
import SwiftUI

struct RunCommandField: NSViewRepresentable {
    @Binding var text: String
    let configuration: CommandFieldView.Configuration
    let focusTrigger: Int
    var onRemoveHistory: (String) -> Void
    var onPreviewTextChange: (String) -> Void
    var onSuggestionListVisibilityChange: (Bool) -> Void
    var onSubmit: () -> Void
    var onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, focusTrigger: focusTrigger)
    }

    func makeNSView(context: Context) -> CommandFieldView {
        let view = CommandFieldView()
        apply(to: view, context: context)
        DispatchQueue.main.async {
            view.focus(selectAll: true)
        }
        return view
    }

    func updateNSView(_ view: CommandFieldView, context: Context) {
        apply(to: view, context: context)
        if context.coordinator.focusTrigger != focusTrigger {
            context.coordinator.focusTrigger = focusTrigger
            view.focus(selectAll: true)
        }
    }

    private func apply(to view: CommandFieldView, context: Context) {
        view.onTextChange = { context.coordinator.text = $0 }
        view.onRemoveHistory = onRemoveHistory
        view.onPreviewTextChange = onPreviewTextChange
        view.onSuggestionListVisibilityChange = onSuggestionListVisibilityChange
        view.onSubmit = onSubmit
        view.onCancel = onCancel
        view.configure(text: text, configuration: configuration)
    }

    final class Coordinator {
        @Binding var text: String
        var focusTrigger: Int

        init(text: Binding<String>, focusTrigger: Int) {
            self._text = text
            self.focusTrigger = focusTrigger
        }
    }
}
