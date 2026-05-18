import AppKit
import SwiftUI

struct ComboBoxView: NSViewRepresentable {
    @Binding var text: String
    let items: [String]
    var onCommit: () -> Void = {}
    var onViewCreated: ((NSComboBox) -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onCommit: onCommit)
    }

    func makeNSView(context: Context) -> NSComboBox {
        let comboBox = NSComboBox()
        comboBox.delegate = context.coordinator
        comboBox.isEditable = true
        comboBox.completes = false
        comboBox.hasVerticalScroller = true
        comboBox.usesDataSource = false
        comboBox.setContentHuggingPriority(.defaultLow, for: .horizontal)
        DispatchQueue.main.async {
            onViewCreated?(comboBox)
        }
        return comboBox
    }

    func updateNSView(_ comboBox: NSComboBox, context: Context) {
        if comboBox.stringValue != text {
            comboBox.stringValue = text
        }

        let currentItems = comboBox.objectValues.compactMap { $0 as? String }
        if currentItems != items {
            comboBox.removeAllItems()
            comboBox.addItems(withObjectValues: items)
        }

        context.coordinator.onCommit = onCommit
    }

    final class Coordinator: NSObject, NSComboBoxDelegate {
        @Binding var text: String
        var onCommit: () -> Void

        init(text: Binding<String>, onCommit: @escaping () -> Void) {
            self._text = text
            self.onCommit = onCommit
        }

        func comboBoxSelectionDidChange(_ notification: Notification) {
            guard let comboBox = notification.object as? NSComboBox else { return }
            let index = comboBox.indexOfSelectedItem
            if index >= 0, let selected = comboBox.objectValues[index] as? String {
                text = selected
            }
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let comboBox = notification.object as? NSComboBox else { return }
            text = comboBox.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            if selector == #selector(NSResponder.insertNewline(_:)) {
                onCommit()
                return true
            }
            return false
        }
    }
}
