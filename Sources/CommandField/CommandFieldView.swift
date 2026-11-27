import AppKit
import RunCore

final class CommandFieldView: NSView, NSTextFieldDelegate, SuggestionPopupDelegate {
    var onTextChange: (String) -> Void = { _ in }
    var onRemoveHistory: (String) -> Void = { _ in }
    var onPreviewTextChange: (String) -> Void = { _ in }
    var onSuggestionListVisibilityChange: (Bool) -> Void = { _ in }
    var onSubmit: () -> Void = {}
    var onCancel: () -> Void = {}

    struct Configuration: Equatable {
        var history: [String] = []
        var visibleSuggestionLimit = 7
        var boldSuggestionCompletion = true
        var suggestionEllipsisMode: SuggestionEllipsisMode = .middle
        var fileModeEnabled = true
        var directoryModeEnabled = true
        var hiddenFileSuggestionMode: HiddenFileSuggestionMode = .conditional
    }

    private let textField = NonVibrantTextField()
    private let clearButton = NSButton()
    private let dropdownButton = NSButton()
    private var popup: SuggestionPopupController?
    private var configuration = Configuration()
    private var suggestions: [CommandSuggestion] = []
    private var lastSyncedText: String?
    private var focusRequestID = 0
    private var suggestionQuery = ""
    private var navigator = SuggestionNavigator()
    private var appearanceObserver: NSObjectProtocol?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupView()
    }

    required init?(coder: NSCoder) { nil }

    override var acceptsFirstResponder: Bool { true }

    deinit {
        if let appearanceObserver {
            NotificationCenter.default.removeObserver(appearanceObserver)
        }
        popup?.hide()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil {
            popup?.hide()
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyTheme()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyTheme()
    }

    override func becomeFirstResponder() -> Bool {
        window?.makeFirstResponder(textField)
        return true
    }

    override func layout() {
        super.layout()
        let buttonWidth: CGFloat = 19
        textField.frame = bounds.insetBy(dx: 5, dy: 2)
        textField.frame.size.width -= 2 * buttonWidth
        clearButton.frame = NSRect(
            x: bounds.maxX - 2 * buttonWidth,
            y: bounds.minY + 2,
            width: buttonWidth - 2,
            height: bounds.height - 4
        )
        dropdownButton.frame = NSRect(
            x: bounds.maxX - buttonWidth,
            y: bounds.minY + 2,
            width: buttonWidth - 2,
            height: bounds.height - 4
        )
        updatePopupFrame()
    }

    func configure(text: String, configuration: Configuration) {
        let textChangedExternally = text != lastSyncedText
        guard textChangedExternally || configuration != self.configuration else { return }

        self.configuration = configuration
        if textChangedExternally {
            lastSyncedText = text
            navigator.finishNavigation()
            if textField.stringValue != text {
                textField.stringValue = text
                updateClearButton()
            }
        }
        refreshSuggestions(showIfFocused: popup?.isVisible == true)
    }

    private func reportTextChange(_ text: String) {
        lastSyncedText = text
        onTextChange(text)
    }

    func focus(selectAll: Bool) {
        focusRequestID += 1
        let requestID = focusRequestID
        DispatchQueue.main.async {
            guard self.focusRequestID == requestID else { return }
            self.window?.makeFirstResponder(self.textField)
            if selectAll {
                self.textField.currentEditor()?.selectAll(nil)
            } else {
                self.placeInsertionPointAtEnd()
            }
        }
    }

    func suggestionPopupDidChoose(_ suggestion: CommandSuggestion) {
        acceptSuggestion(suggestion)
    }

    func suggestionPopupSelectionDidChange(_ suggestion: CommandSuggestion) {
        previewSuggestion(suggestion)
    }

    func suggestionPopupDidRequestRemoval(_ suggestion: CommandSuggestion) {
        removeSuggestion(suggestion)
    }

    func controlTextDidChange(_ notification: Notification) {
        navigator.finishNavigation()
        reportTextChange(textField.stringValue)
        updateClearButton()
        refreshSuggestions(showIfFocused: true)
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            if self.window?.firstResponder !== self.textField.currentEditor() {
                self.popup?.hide()
            }
        }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveDown(_:)):
            showOrMoveSelection(by: 1)
            return true
        case #selector(NSResponder.moveUp(_:)):
            showOrMoveSelection(by: -1)
            return true
        case #selector(NSResponder.insertNewline(_:)):
            if runSelectedSuggestion() {
                return true
            }
            popup?.hide()
            onSubmit()
            return true
        case #selector(NSResponder.insertTab(_:)):
            if let popup, popup.isVisible {
                if let suggestion = popup.selectedSuggestion ?? suggestions.first {
                    previewSuggestion(suggestion)
                    commitVisibleText()
                }
                popup.hide()
            }
            return true
        case #selector(NSResponder.deleteToBeginningOfLine(_:)),
             #selector(NSResponder.deleteForward(_:)):
            if popup?.isVisible == true, let suggestion = popup?.selectedSuggestion, suggestion.kind == .history {
                removeSuggestion(suggestion)
                return true
            }
            return false
        case #selector(NSResponder.cancelOperation(_:)):
            if popup?.isVisible == true {
                if let typedText = navigator.textBeforeNavigation {
                    restoreTypedText(typedText)
                    commitVisibleText()
                }
                popup?.hide()
            } else {
                onCancel()
            }
            return true
        default:
            return false
        }
    }

    private func setupView() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.textBackgroundColor.cgColor
        layer?.borderColor = NSColor.separatorColor.cgColor
        layer?.borderWidth = 1
        layer?.cornerRadius = 4

        textField.isBordered = false
        textField.drawsBackground = false
        textField.focusRingType = .none
        textField.font = .systemFont(ofSize: NSFont.systemFontSize)
        textField.lineBreakMode = .byTruncatingTail
        textField.maximumNumberOfLines = 1
        textField.cell?.wraps = false
        textField.cell?.isScrollable = true
        textField.cell?.usesSingleLineMode = true
        textField.delegate = self
        textField.setAccessibilityIdentifier(UITestingContract.commandFieldIdentifier)
        addSubview(textField)

        clearButton.isBordered = false
        clearButton.bezelStyle = .regularSquare
        clearButton.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: String(localized: "Clear", comment: "Accessibility label of the button that empties the command field"))
        clearButton.imagePosition = .imageOnly
        clearButton.target = self
        clearButton.action = #selector(clearText)
        clearButton.isHidden = true
        addSubview(clearButton)

        dropdownButton.isBordered = false
        dropdownButton.bezelStyle = .regularSquare
        dropdownButton.image = NSImage(systemSymbolName: "chevron.down", accessibilityDescription: String(localized: "Show suggestions", comment: "Accessibility label of the button that opens the suggestion list"))
        dropdownButton.imagePosition = .imageOnly
        dropdownButton.target = self
        dropdownButton.action = #selector(toggleSuggestions)
        addSubview(dropdownButton)

        appearanceObserver = NotificationCenter.default.addObserver(
            forName: AppSettings.appearanceSettingsChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.applyTheme()
        }
        applyTheme()
    }

    private func applyTheme() {
        let isOnGlass = AppSettings.shared.liquidGlassEnabled
        let opaqueBackgroundColor = effectiveAppearance.resolvedCGColor(.textBackgroundColor)
        if isOnGlass {
            layer?.backgroundColor = opaqueBackgroundColor.copy(alpha: 0.5)
            layer?.borderColor = effectiveAppearance.resolvedCGColor(.labelColor).copy(alpha: 0.3)
        } else {
            layer?.backgroundColor = opaqueBackgroundColor
            layer?.borderColor = effectiveAppearance.resolvedCGColor(.separatorColor)
        }
        // On a glass backdrop the inherited appearance is a vibrant one, whose label color is a gray meant to be
        // blended with what's behind the window. The command text should read like ordinary text instead.
        let ordinaryAppearance = NSAppearance(named: effectiveAppearance.isDark ? .darkAqua : .aqua)
        for subview in [textField, clearButton, dropdownButton] where subview.appearance?.name != ordinaryAppearance?.name {
            subview.appearance = ordinaryAppearance
        }
        textField.textColor = .labelColor
        textField.currentEditor()?.textColor = .labelColor
        clearButton.contentTintColor = .secondaryLabelColor
        dropdownButton.contentTintColor = .secondaryLabelColor
        popup?.applyAppearance(from: window)
    }

    private var visibleSuggestionLimit: Int {
        configuration.visibleSuggestionLimit.clamped(to: 3...20)
    }

    private var suggestionStyle: SuggestionStyle {
        SuggestionStyle(
            query: suggestionQuery,
            boldCompletion: configuration.boldSuggestionCompletion,
            ellipsisMode: configuration.suggestionEllipsisMode
        )
    }

    private func popupController() -> SuggestionPopupController {
        if let popup { return popup }
        let controller = SuggestionPopupController()
        controller.delegate = self
        controller.onVisibilityChange = { [weak self] isVisible in
            self?.onSuggestionListVisibilityChange(isVisible)
        }
        popup = controller
        return controller
    }

    @objc private func clearText() {
        navigator.finishNavigation()
        textField.stringValue = ""
        reportTextChange("")
        updateClearButton()
        refreshSuggestions(showIfFocused: false)
        popup?.hide()
        window?.makeFirstResponder(textField)
    }

    private func updateClearButton() {
        clearButton.isHidden = textField.stringValue.isEmpty
    }

    @objc private func toggleSuggestions() {
        if popup?.isVisible == true {
            popup?.hide()
        } else {
            showOrMoveSelection(by: 1)
        }
        focus(selectAll: false)
    }

    private func removeSuggestion(_ suggestion: CommandSuggestion) {
        guard suggestion.kind == .history else { return }
        let removedIndex = suggestions.firstIndex(where: { $0.value == suggestion.value })
        let selectedIndex = popup?.selectedIndex
        configuration.history.removeAll { $0 == suggestion.value }
        onRemoveHistory(suggestion.value)
        if textField.stringValue != suggestionQuery {
            textField.stringValue = suggestionQuery
            updateClearButton()
        }
        updateSuggestions()
        guard !suggestions.isEmpty else {
            popup?.hide()
            return
        }
        let newSelection = SuggestionNavigator.selectionAfterRemoving(
            at: removedIndex,
            previousSelection: selectedIndex,
            remainingCount: suggestions.count
        )
        popup?.update(suggestions: suggestions, selectedIndex: newSelection, style: suggestionStyle)
        updatePopupFrame()
    }

    private func refreshSuggestions(showIfFocused: Bool) {
        updateSuggestions()

        if suggestions.isEmpty {
            popup?.hide()
        } else if showIfFocused && window?.firstResponder === textField.currentEditor() {
            showSuggestions(selecting: nil)
        } else if let popup, popup.isVisible {
            popup.update(suggestions: suggestions, selectedIndex: popup.selectedIndex, style: suggestionStyle)
            updatePopupFrame()
        }
    }

    private func showSuggestions(selecting selectedIndex: Int?) {
        guard !suggestions.isEmpty, let window else { return }
        popupController().show(
            suggestions: suggestions,
            selectedIndex: selectedIndex,
            visibleSuggestionLimit: visibleSuggestionLimit,
            style: suggestionStyle,
            relativeTo: self,
            parentWindow: window
        )
    }

    private func updatePopupFrame() {
        guard let popup, popup.isVisible, let window else { return }
        popup.position(
            relativeTo: self,
            parentWindow: window,
            visibleSuggestionLimit: visibleSuggestionLimit
        )
    }

    private func showOrMoveSelection(by offset: Int) {
        if popup?.isVisible != true {
            updateSuggestions()
        }
        guard !suggestions.isEmpty else { return }

        let nextIndex = navigator.moveSelection(
            from: popup?.selectedIndex,
            by: offset,
            suggestionCount: suggestions.count,
            currentText: textField.stringValue
        )

        if let nextIndex {
            if let popup, popup.isVisible {
                popup.select(index: nextIndex)
            } else {
                showSuggestions(selecting: nextIndex)
            }
        } else {
            popup?.deselect()
            if let typedText = navigator.textBeforeNavigation {
                restoreTypedText(typedText)
            }
        }
    }

    private func restoreTypedText(_ text: String) {
        guard textField.stringValue != text else { return }
        focusRequestID += 1
        textField.stringValue = text
        updateClearButton()
        onPreviewTextChange(text)
        placeInsertionPointAtEnd()
    }

    private func updateSuggestions() {
        suggestionQuery = textField.stringValue
        suggestions = CommandSuggestion.suggestions(
            for: suggestionQuery,
            history: configuration.history,
            fileModeEnabled: configuration.fileModeEnabled,
            directoryModeEnabled: configuration.directoryModeEnabled,
            hiddenFileSuggestionMode: configuration.hiddenFileSuggestionMode
        )
        dropdownButton.isEnabled = !suggestions.isEmpty
    }

    private func runSelectedSuggestion() -> Bool {
        guard let suggestion = popup?.selectedSuggestion else { return false }
        previewSuggestion(suggestion)
        commitVisibleText()
        popup?.hide()
        onSubmit()
        return true
    }

    private func acceptSuggestion(_ suggestion: CommandSuggestion) {
        previewSuggestion(suggestion)
        commitVisibleText()
        popup?.hide()
        focus(selectAll: false)
    }

    private func previewSuggestion(_ suggestion: CommandSuggestion) {
        guard textField.stringValue != suggestion.value else { return }
        focusRequestID += 1
        textField.stringValue = suggestion.value
        updateClearButton()
        onPreviewTextChange(suggestion.value)
        placeInsertionPointAtEnd()
    }

    private func commitVisibleText() {
        navigator.finishNavigation()
        reportTextChange(textField.stringValue)
    }

    private func placeInsertionPointAtEnd() {
        let end = textField.stringValue.utf16.count
        textField.currentEditor()?.selectedRange = NSRange(location: end, length: 0)
    }
}

/// Text field that AppKit never blends with a glass or blurred backdrop, nor does the field editor drawing the text
/// while it is typed, so the command reads like ordinary text.
final class NonVibrantTextField: NSTextField {
    override class var cellClass: AnyClass? {
        get { NonVibrantTextFieldCell.self }
        set {}
    }

    override var allowsVibrancy: Bool { false }
}

private final class NonVibrantTextFieldCell: NSTextFieldCell {
    private lazy var fieldEditor: NonVibrantFieldEditor = {
        let editor = NonVibrantFieldEditor()
        editor.isFieldEditor = true
        return editor
    }()

    override func fieldEditor(for controlView: NSView) -> NSTextView? {
        fieldEditor
    }
}

private final class NonVibrantFieldEditor: NSTextView {
    override var allowsVibrancy: Bool { false }
}

private extension NSAppearance {
    var isDark: Bool {
        bestMatch(from: [.aqua, .darkAqua, .vibrantLight, .vibrantDark]).map { [.darkAqua, .vibrantDark].contains($0) } ?? false
    }
}
