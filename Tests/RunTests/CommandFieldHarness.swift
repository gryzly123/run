import AppKit
import RunCore
@testable import Run

/// Puts a `CommandFieldView` in an off-screen window and drives it the way the keyboard and SwiftUI would.
@MainActor
final class CommandFieldHarness {
    let field = CommandFieldView(frame: NSRect(x: 0, y: 0, width: 300, height: 22))
    private let window: NSWindow
    private var configuration: CommandFieldView.Configuration

    /// The text last reported through `onTextChange`.
    private(set) var reportedText = ""
    private(set) var submittedTexts: [String] = []
    private(set) var cancelCount = 0
    private(set) var removedHistoryEntries: [String] = []

    init(history: [String]) {
        var configuration = CommandFieldView.Configuration()
        configuration.history = history
        self.configuration = configuration

        window = NSWindow(
            contentRect: NSRect(x: -20_000, y: -20_000, width: 300, height: 60),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView?.addSubview(field)

        field.onTextChange = { [unowned self] text in reportedText = text }
        field.onSubmit = { [unowned self] text in submittedTexts.append(text) }
        field.onCancel = { [unowned self] in cancelCount += 1 }
        field.onRemoveHistory = { [unowned self] in removedHistoryEntries.append($0) }

        rerender()
        window.orderFront(nil)
        window.makeFirstResponder(field)
    }

    func close() {
        window.childWindows?.forEach { $0.orderOut(nil) }
        window.orderOut(nil)
    }

    // MARK: Driving

    func rerender() {
        field.configure(configuration)
    }

    func setText(_ text: String) {
        field.setText(text)
    }

    func type(_ text: String) {
        textField.stringValue = text
        field.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: textField))
    }

    func press(_ command: Selector) {
        _ = field.control(textField, textView: fieldEditor, doCommandBy: command)
    }

    func pressArrowDown() { press(#selector(NSResponder.moveDown(_:))) }
    func pressArrowUp() { press(#selector(NSResponder.moveUp(_:))) }
    func pressTab() { press(#selector(NSResponder.insertTab(_:))) }
    func pressEnter() { press(#selector(NSResponder.insertNewline(_:))) }
    func pressEscape() { press(#selector(NSResponder.cancelOperation(_:))) }
    func pressForwardDelete() { press(#selector(NSResponder.deleteForward(_:))) }

    // MARK: Observing

    var visibleText: String { textField.stringValue }

    /// Whether AppKit may blend the typed text with a glass backdrop, through the field or the editor drawing it.
    var textAllowsVibrancy: Bool { textField.allowsVibrancy || fieldEditor.allowsVibrancy }

    var isSuggestionListVisible: Bool { suggestionWindow?.isVisible == true }

    var suggestionCount: Int { suggestionTable?.numberOfRows ?? 0 }

    var highlightedRow: Int? {
        guard let selectedRow = suggestionTable?.selectedRow, selectedRow >= 0 else { return nil }
        return selectedRow
    }

    // MARK: View lookup

    private var textField: NSTextField {
        field.subviews.compactMap { $0 as? NSTextField }.first!
    }

    private var fieldEditor: NSTextView {
        textField.currentEditor() as! NSTextView
    }

    private var suggestionWindow: NSWindow? {
        window.childWindows?.first
    }

    private var suggestionTable: NSTableView? {
        guard isSuggestionListVisible else { return nil }
        return suggestionWindow?.contentView.flatMap(Self.firstTableView(in:))
    }

    private static func firstTableView(in view: NSView) -> NSTableView? {
        if let tableView = view as? NSTableView { return tableView }
        return view.subviews.lazy.compactMap(firstTableView(in:)).first
    }
}
