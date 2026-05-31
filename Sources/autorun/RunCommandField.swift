import AppKit
import SwiftUI

struct RunCommandField: NSViewRepresentable {
    @Binding var text: String
    let items: [String]
    let visibleSuggestionLimit: Int
    let boldSuggestionCompletion: Bool
    let suggestionEllipsisMode: SuggestionEllipsisMode
    let fileModeEnabled: Bool
    let directoryModeEnabled: Bool
    let focusTrigger: Int
    var onRemoveHistory: (String) -> Void
    var onSubmit: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            text: $text,
            focusTrigger: focusTrigger,
            onRemoveHistory: onRemoveHistory,
            onSubmit: onSubmit
        )
    }

    func makeNSView(context: Context) -> CommandFieldView {
        let view = CommandFieldView()
        view.onTextChange = { context.coordinator.text = $0 }
        view.onRemoveHistory = { context.coordinator.onRemoveHistory($0) }
        view.onSubmit = { context.coordinator.onSubmit() }
        view.configure(
            text: text,
            history: items,
            visibleSuggestionLimit: visibleSuggestionLimit,
            boldSuggestionCompletion: boldSuggestionCompletion,
            suggestionEllipsisMode: suggestionEllipsisMode,
            fileModeEnabled: fileModeEnabled,
            directoryModeEnabled: directoryModeEnabled
        )
        DispatchQueue.main.async {
            view.focus(selectAll: true)
        }
        return view
    }

    func updateNSView(_ view: CommandFieldView, context: Context) {
        view.configure(
            text: text,
            history: items,
            visibleSuggestionLimit: visibleSuggestionLimit,
            boldSuggestionCompletion: boldSuggestionCompletion,
            suggestionEllipsisMode: suggestionEllipsisMode,
            fileModeEnabled: fileModeEnabled,
            directoryModeEnabled: directoryModeEnabled
        )
        view.onRemoveHistory = { context.coordinator.onRemoveHistory($0) }
        view.onSubmit = { context.coordinator.onSubmit() }

        if context.coordinator.focusTrigger != focusTrigger {
            context.coordinator.focusTrigger = focusTrigger
            view.focus(selectAll: true)
        }
    }

    final class Coordinator {
        @Binding var text: String
        var focusTrigger: Int
        var onRemoveHistory: (String) -> Void
        var onSubmit: () -> Void

        init(
            text: Binding<String>,
            focusTrigger: Int,
            onRemoveHistory: @escaping (String) -> Void,
            onSubmit: @escaping () -> Void
        ) {
            self._text = text
            self.focusTrigger = focusTrigger
            self.onRemoveHistory = onRemoveHistory
            self.onSubmit = onSubmit
        }
    }
}

final class CommandFieldView: NSView, NSTextFieldDelegate, SuggestionPopupDelegate {
    var onTextChange: (String) -> Void = { _ in }
    var onRemoveHistory: (String) -> Void = { _ in }
    var onSubmit: () -> Void = {}

    private let textField = NSTextField()
    private let dropdownButton = NSButton()
    private let popup = SuggestionPopupController()
    private var history: [String] = []
    private var suggestions: [CommandSuggestion] = []
    private var shouldSkipNextConfigureRefresh = false
    private var focusRequestID = 0
    private var visibleSuggestionLimit = 7
    private var boldSuggestionCompletion = true
    private var suggestionEllipsisMode: SuggestionEllipsisMode = .middle
    private var fileModeEnabled = true
    private var directoryModeEnabled = true
    private var suggestionQuery = ""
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
        popup.hide()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil {
            popup.hide()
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
        textField.frame.size.width -= buttonWidth
        dropdownButton.frame = NSRect(
            x: bounds.maxX - buttonWidth,
            y: bounds.minY + 2,
            width: buttonWidth - 2,
            height: bounds.height - 4
        )
        updatePopupFrame()
    }

    func configure(
        text: String,
        history: [String],
        visibleSuggestionLimit: Int,
        boldSuggestionCompletion: Bool,
        suggestionEllipsisMode: SuggestionEllipsisMode,
        fileModeEnabled: Bool,
        directoryModeEnabled: Bool
    ) {
        self.history = history
        self.visibleSuggestionLimit = min(max(visibleSuggestionLimit, 3), 20)
        self.boldSuggestionCompletion = boldSuggestionCompletion
        self.suggestionEllipsisMode = suggestionEllipsisMode
        self.fileModeEnabled = fileModeEnabled
        self.directoryModeEnabled = directoryModeEnabled
        if textField.stringValue != text {
            textField.stringValue = text
        }
        guard !shouldSkipNextConfigureRefresh else {
            shouldSkipNextConfigureRefresh = false
            return
        }
        refreshSuggestions(showIfFocused: popup.isVisible)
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
        guard suggestion.kind == .history else { return }
        history.removeAll { $0 == suggestion.value }
        onRemoveHistory(suggestion.value)
        refreshSuggestions(showIfFocused: true)
    }

    func controlTextDidChange(_ notification: Notification) {
        onTextChange(textField.stringValue)
        refreshSuggestions(showIfFocused: true)
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            if self.window?.firstResponder !== self.textField.currentEditor() {
                self.popup.hide()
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
            popup.hide()
            onSubmit()
            return true
        case #selector(NSResponder.insertTab(_:)):
            popup.hide()
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            popup.hide()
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
        addSubview(textField)

        dropdownButton.isBordered = false
        dropdownButton.bezelStyle = .regularSquare
        dropdownButton.image = NSImage(systemSymbolName: "chevron.down", accessibilityDescription: "Show suggestions")
        dropdownButton.imagePosition = .imageOnly
        dropdownButton.target = self
        dropdownButton.action = #selector(toggleSuggestions)
        addSubview(dropdownButton)

        popup.delegate = self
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
        layer?.backgroundColor = resolvedCGColor(.textBackgroundColor)
        layer?.borderColor = resolvedCGColor(.separatorColor)
        textField.textColor = .labelColor
        textField.currentEditor()?.textColor = .labelColor
        dropdownButton.contentTintColor = .secondaryLabelColor
        popup.applyAppearance(from: window)
    }

    private func resolvedCGColor(_ color: NSColor) -> CGColor {
        var resolvedColor = color.cgColor
        effectiveAppearance.performAsCurrentDrawingAppearance {
            resolvedColor = color.cgColor
        }
        return resolvedColor
    }

    @objc private func toggleSuggestions() {
        if popup.isVisible {
            popup.hide()
        } else {
            showOrMoveSelection(by: 1)
        }
        focus(selectAll: false)
    }

    private func refreshSuggestions(showIfFocused: Bool) {
        suggestionQuery = textField.stringValue
        suggestions = CommandSuggestion.suggestions(
            for: textField.stringValue,
            history: history,
            fileModeEnabled: fileModeEnabled,
            directoryModeEnabled: directoryModeEnabled
        )
        dropdownButton.isEnabled = !suggestions.isEmpty

        if suggestions.isEmpty {
            popup.hide()
        } else if showIfFocused && window?.firstResponder === textField.currentEditor() {
            showSuggestions(selecting: nil)
        } else if popup.isVisible {
            popup.update(
                suggestions: suggestions,
                selectedIndex: popup.selectedIndex,
                query: suggestionQuery,
                boldCompletion: boldSuggestionCompletion,
                ellipsisMode: suggestionEllipsisMode
            )
            updatePopupFrame()
        }
    }

    private func showSuggestions(selecting selectedIndex: Int?) {
        guard !suggestions.isEmpty, let window else { return }
        popup.show(
            suggestions: suggestions,
            selectedIndex: selectedIndex,
            visibleSuggestionLimit: visibleSuggestionLimit,
            query: suggestionQuery,
            boldCompletion: boldSuggestionCompletion,
            ellipsisMode: suggestionEllipsisMode,
            relativeTo: self,
            parentWindow: window
        )
    }

    private func updatePopupFrame() {
        guard popup.isVisible, let window else { return }
        popup.position(
            relativeTo: self,
            parentWindow: window,
            visibleSuggestionLimit: visibleSuggestionLimit
        )
    }

    private func showOrMoveSelection(by offset: Int) {
        if !popup.isVisible {
            suggestionQuery = textField.stringValue
            suggestions = CommandSuggestion.suggestions(
                for: textField.stringValue,
                history: history,
                fileModeEnabled: fileModeEnabled,
                directoryModeEnabled: directoryModeEnabled
            )
            dropdownButton.isEnabled = !suggestions.isEmpty
        }
        guard !suggestions.isEmpty else { return }

        let current = popup.selectedIndex ?? (offset > 0 ? -1 : suggestions.count)
        let next = (current + offset + suggestions.count) % suggestions.count
        if popup.isVisible {
            popup.select(index: next)
        } else {
            showSuggestions(selecting: next)
        }
    }

    private func runSelectedSuggestion() -> Bool {
        guard let suggestion = popup.selectedSuggestion else { return false }
        previewSuggestion(suggestion)
        popup.hide()
        onSubmit()
        return true
    }

    private func acceptSuggestion(_ suggestion: CommandSuggestion) {
        previewSuggestion(suggestion)
        popup.hide()
        focus(selectAll: false)
    }

    private func previewSuggestion(_ suggestion: CommandSuggestion) {
        guard textField.stringValue != suggestion.value else { return }
        focusRequestID += 1
        shouldSkipNextConfigureRefresh = true
        textField.stringValue = suggestion.value
        onTextChange(suggestion.value)
        placeInsertionPointAtEnd()
    }

    private func placeInsertionPointAtEnd() {
        let end = textField.stringValue.utf16.count
        textField.currentEditor()?.selectedRange = NSRange(location: end, length: 0)
    }
}

private protocol SuggestionPopupDelegate: AnyObject {
    func suggestionPopupDidChoose(_ suggestion: CommandSuggestion)
    func suggestionPopupSelectionDidChange(_ suggestion: CommandSuggestion)
    func suggestionPopupDidRequestRemoval(_ suggestion: CommandSuggestion)
}

private final class SuggestionPopupController: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    weak var delegate: SuggestionPopupDelegate?

    private let window: NSWindow
    private let contentView = NSVisualEffectView()
    private let scrollView = NSScrollView()
    private let tableView = SuggestionTableView()
    private var suggestions: [CommandSuggestion] = []
    private var currentSelectedIndex: Int?
    private var localMouseDownMonitor: Any?
    private var globalMouseDownMonitor: Any?
    private weak var anchorView: NSView?

    var selectedIndex: Int? {
        currentSelectedIndex
    }

    var selectedSuggestion: CommandSuggestion? {
        guard let selectedIndex, suggestions.indices.contains(selectedIndex) else { return nil }
        return suggestions[selectedIndex]
    }

    var isVisible: Bool {
        window.isVisible
    }

    override init() {
        window = NSWindow(
            contentRect: .zero,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        super.init()
        setupWindow()
    }

    deinit {
        removeMouseDownMonitors()
    }

    func show(
        suggestions: [CommandSuggestion],
        selectedIndex: Int?,
        visibleSuggestionLimit: Int,
        query: String,
        boldCompletion: Bool,
        ellipsisMode: SuggestionEllipsisMode,
        relativeTo anchorView: NSView,
        parentWindow: NSWindow
    ) {
        self.anchorView = anchorView
        update(
            suggestions: suggestions,
            selectedIndex: selectedIndex,
            query: query,
            boldCompletion: boldCompletion,
            ellipsisMode: ellipsisMode
        )
        position(
            relativeTo: anchorView,
            parentWindow: parentWindow,
            visibleSuggestionLimit: visibleSuggestionLimit
        )
        if window.parent !== parentWindow {
            parentWindow.addChildWindow(window, ordered: .above)
        }
        applyAppearance(from: parentWindow)
        window.orderFront(nil)
        installMouseDownMonitors()
    }

    func applyAppearance(from parentWindow: NSWindow?) {
        window.appearance = parentWindow?.effectiveAppearance ?? AppSettings.shared.appearanceMode.nsAppearance
        contentView.layer?.borderColor = resolvedCGColor(.separatorColor)
        tableView.reloadData()
    }

    func update(
        suggestions: [CommandSuggestion],
        selectedIndex: Int?,
        query: String,
        boldCompletion: Bool,
        ellipsisMode: SuggestionEllipsisMode
    ) {
        self.suggestions = suggestions
        tableView.query = query
        tableView.boldCompletion = boldCompletion
        tableView.ellipsisMode = ellipsisMode
        tableView.reloadData()

        if let selectedIndex, suggestions.indices.contains(selectedIndex) {
            select(index: selectedIndex)
        } else {
            currentSelectedIndex = nil
            tableView.deselectAll(nil)
        }
    }

    func select(index: Int) {
        guard suggestions.indices.contains(index) else { return }
        currentSelectedIndex = index
        tableView.selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
        tableView.scrollRowToVisible(index)
        updateVisibleSelectionState()
    }

    func position(relativeTo anchorView: NSView, parentWindow: NSWindow, visibleSuggestionLimit: Int) {
        let rowHeight: CGFloat = 24
        let verticalPadding: CGFloat = 20
        let iconOffset: CGFloat = 26
        let maxVisibleRows = min(suggestions.count, visibleSuggestionLimit)
        let height = CGFloat(maxVisibleRows) * rowHeight + verticalPadding
        let originInWindow = anchorView.convert(NSPoint(x: 0, y: anchorView.bounds.minY), to: nil)
        let originOnScreen = parentWindow.convertPoint(toScreen: originInWindow)
        let frame = NSRect(
            x: originOnScreen.x - iconOffset,
            y: originOnScreen.y - height - 2,
            width: anchorView.bounds.width + iconOffset,
            height: height
        )
        window.setFrame(frame, display: true)
    }

    func hide() {
        currentSelectedIndex = nil
        removeMouseDownMonitors()
        window.orderOut(nil)
        window.parent?.removeChildWindow(window)
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        suggestions.count
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        24
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard suggestions.indices.contains(row) else { return nil }
        let identifier = NSUserInterfaceItemIdentifier("SuggestionCell")
        let cell = tableView.makeView(withIdentifier: identifier, owner: self) as? SuggestionCellView
            ?? SuggestionCellView()
        cell.identifier = identifier
        cell.configure(
            with: suggestions[row],
            query: self.tableView.query,
            boldCompletion: self.tableView.boldCompletion,
            ellipsisMode: self.tableView.ellipsisMode
        )
        cell.setSelected(row == currentSelectedIndex)
        cell.onRemove = { [weak self] in
            guard let self, self.suggestions.indices.contains(row) else { return }
            self.delegate?.suggestionPopupDidRequestRemoval(self.suggestions[row])
        }
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        let selectedRow = tableView.selectedRow
        currentSelectedIndex = selectedRow >= 0 ? selectedRow : nil
        updateVisibleSelectionState()
        if let selectedSuggestion {
            delegate?.suggestionPopupSelectionDidChange(selectedSuggestion)
        }
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        SuggestionRowView()
    }

    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
        true
    }

    func tableView(_ tableView: NSTableView, didClick tableColumn: NSTableColumn) {
        chooseSelectedSuggestion()
    }

    private func setupWindow() {
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.level = .popUpMenu
        window.collectionBehavior = [.transient, .ignoresCycle]
        window.acceptsMouseMovedEvents = true

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("Suggestion"))
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.rowHeight = 24
        tableView.intercellSpacing = .zero
        tableView.backgroundColor = .clear
        tableView.selectionHighlightStyle = .regular
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.action = #selector(chooseSelectedSuggestion)
        tableView.doubleAction = #selector(chooseSelectedSuggestion)
        tableView.onHoverRow = { [weak self] row in
            self?.selectRow(row)
        }

        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.contentInsets = NSEdgeInsets(top: 4, left: 0, bottom: 4, right: 0)
        scrollView.documentView = tableView

        contentView.material = .popover
        contentView.blendingMode = .behindWindow
        contentView.state = .active
        contentView.wantsLayer = true
        contentView.layer?.cornerRadius = 5
        contentView.layer?.borderColor = NSColor.separatorColor.cgColor
        contentView.layer?.borderWidth = 0.5
        contentView.addSubview(scrollView)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: contentView.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])
        window.contentView = contentView
    }

    private func resolvedCGColor(_ color: NSColor) -> CGColor {
        var resolvedColor = color.cgColor
        window.effectiveAppearance.performAsCurrentDrawingAppearance {
            resolvedColor = color.cgColor
        }
        return resolvedColor
    }

    @objc private func chooseSelectedSuggestion() {
        guard let selectedSuggestion else { return }
        delegate?.suggestionPopupDidChoose(selectedSuggestion)
    }

    private func selectRow(_ row: Int) {
        guard suggestions.indices.contains(row), row != currentSelectedIndex else { return }
        tableView.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
    }

    private func updateVisibleSelectionState() {
        let visibleRows = tableView.rows(in: tableView.visibleRect)
        guard visibleRows.location != NSNotFound else { return }

        for row in visibleRows.location..<(visibleRows.location + visibleRows.length) {
            let cell = tableView.view(atColumn: 0, row: row, makeIfNecessary: false) as? SuggestionCellView
            cell?.setSelected(row == currentSelectedIndex)
            tableView.rowView(atRow: row, makeIfNecessary: false)?.needsDisplay = true
        }
    }

    private func installMouseDownMonitors() {
        guard localMouseDownMonitor == nil, globalMouseDownMonitor == nil else { return }

        localMouseDownMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self, self.isVisible else { return event }

            if event.window === self.window || self.isEventInsideAnchor(event) {
                return event
            }

            self.hide()
            return event
        }

        globalMouseDownMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.hide()
        }
    }

    private func removeMouseDownMonitors() {
        if let localMouseDownMonitor {
            NSEvent.removeMonitor(localMouseDownMonitor)
            self.localMouseDownMonitor = nil
        }

        if let globalMouseDownMonitor {
            NSEvent.removeMonitor(globalMouseDownMonitor)
            self.globalMouseDownMonitor = nil
        }
    }

    private func isEventInsideAnchor(_ event: NSEvent) -> Bool {
        guard let anchorView, event.window === anchorView.window else { return false }
        let point = anchorView.convert(event.locationInWindow, from: nil)
        return anchorView.bounds.contains(point)
    }
}

private final class SuggestionRowView: NSTableRowView {
    override func drawSelection(in dirtyRect: NSRect) {
        guard selectionHighlightStyle != .none else { return }

        let selectionRect = bounds.insetBy(dx: 4, dy: 1)
        NSColor.controlAccentColor.setFill()
        selectionRect.fill()
    }
}

private final class SuggestionTableView: NSTableView {
    var onHoverRow: ((Int) -> Void)?
    var query = ""
    var boldCompletion = true
    var ellipsisMode: SuggestionEllipsisMode = .middle
    private var trackingArea: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }

        let newTrackingArea = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .activeAlways, .inVisibleRect],
            owner: self
        )
        addTrackingArea(newTrackingArea)
        trackingArea = newTrackingArea
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let row = row(at: point)
        if row >= 0 {
            onHoverRow?(row)
        }
        super.mouseMoved(with: event)
    }
}

private final class SuggestionCellView: NSTableCellView {
    private enum Layout {
        static let horizontalPadding: CGFloat = -6
        static let iconWidth: CGFloat = 14
        static let iconTextSpacing: CGFloat = 6
        static let removeButtonWidth: CGFloat = 18
        static let removeButtonSpacing: CGFloat = 6
    }

    private let iconView = NSImageView()
    private let titleField = NSTextField(labelWithString: "")
    private let removeButton = NSButton()
    private var isSuggestionSelected = false
    var onRemove: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupView()
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()

        let titleHeight = titleField.intrinsicContentSize.height
        let iconX = Layout.horizontalPadding
        iconView.frame = NSRect(
            x: iconX,
            y: (bounds.height - Layout.iconWidth) / 2,
            width: Layout.iconWidth,
            height: Layout.iconWidth
        )

        let titleX = iconX + Layout.iconWidth + Layout.iconTextSpacing
        let removeButtonX = bounds.maxX - Layout.horizontalPadding - Layout.removeButtonWidth
        let titleRight = removeButton.isHidden ? bounds.maxX - Layout.horizontalPadding : removeButtonX - Layout.removeButtonSpacing
        titleField.frame = NSRect(
            x: titleX,
            y: (bounds.height - titleHeight) / 2,
            width: max(0, titleRight - titleX),
            height: titleHeight
        )

        removeButton.frame = NSRect(
            x: removeButtonX,
            y: (bounds.height - Layout.removeButtonWidth) / 2,
            width: Layout.removeButtonWidth,
            height: Layout.removeButtonWidth
        )
    }

    func configure(
        with suggestion: CommandSuggestion,
        query: String,
        boldCompletion: Bool,
        ellipsisMode: SuggestionEllipsisMode
    ) {
        let image = NSImage(systemSymbolName: suggestion.systemImageName, accessibilityDescription: nil)
        image?.isTemplate = true
        iconView.image = image
        titleField.lineBreakMode = ellipsisMode.nsLineBreakMode
        titleField.attributedStringValue = attributedTitle(
            suggestion.value,
            query: query,
            boldCompletion: boldCompletion,
            ellipsisMode: ellipsisMode
        )
        removeButton.isHidden = suggestion.kind != .history
        updateColors()
        needsLayout = true
    }

    func setSelected(_ isSelected: Bool) {
        isSuggestionSelected = isSelected
        updateColors()
    }

    private func setupView() {
        iconView.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 12, weight: .regular)
        titleField.lineBreakMode = .byTruncatingMiddle
        titleField.font = .systemFont(ofSize: 12)
        titleField.maximumNumberOfLines = 1
        titleField.cell?.wraps = false
        titleField.cell?.isScrollable = false
        titleField.cell?.usesSingleLineMode = true
        updateColors()

        removeButton.isBordered = false
        removeButton.bezelStyle = .regularSquare
        removeButton.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "Remove from history")
        removeButton.imagePosition = .imageOnly
        removeButton.target = self
        removeButton.action = #selector(removeSuggestion)
        removeButton.isHidden = true

        addSubview(iconView)
        addSubview(titleField)
        addSubview(removeButton)
    }

    private func updateColors() {
        let color: NSColor = isSuggestionSelected ? .selectedControlTextColor : .labelColor
        let secondaryColor: NSColor = isSuggestionSelected ? .selectedControlTextColor : .secondaryLabelColor
        iconView.contentTintColor = color
        removeButton.contentTintColor = secondaryColor
        titleField.textColor = color
        if titleField.attributedStringValue.length > 0 {
            let mutableTitle = NSMutableAttributedString(attributedString: titleField.attributedStringValue)
            mutableTitle.addAttribute(.foregroundColor, value: color, range: NSRange(location: 0, length: mutableTitle.length))
            titleField.attributedStringValue = mutableTitle
        }
    }

    private func attributedTitle(
        _ value: String,
        query: String,
        boldCompletion: Bool,
        ellipsisMode: SuggestionEllipsisMode
    ) -> NSAttributedString {
        let font = NSFont.systemFont(ofSize: 12)
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineBreakMode = ellipsisMode.nsLineBreakMode
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .paragraphStyle: paragraphStyle,
        ]
        let title = NSMutableAttributedString(string: value, attributes: attributes)

        guard boldCompletion,
              !query.isEmpty,
              value.range(of: query, options: [.caseInsensitive, .anchored]) != nil else {
            return title
        }

        let prefixLength = query.utf16.count
        guard prefixLength < title.length else { return title }

        title.addAttribute(
            .font,
            value: NSFont.boldSystemFont(ofSize: 12),
            range: NSRange(location: prefixLength, length: title.length - prefixLength)
        )
        return title
    }

    @objc private func removeSuggestion() {
        onRemove?()
    }
}

struct CommandSuggestion {
    enum Kind: String {
        case history
        case directory
        case file
    }

    let value: String
    let kind: Kind

    var id: String { "\(kind.rawValue):\(value)" }

    var systemImageName: String {
        switch kind {
        case .history: "clock"
        case .directory: "folder"
        case .file: "doc"
        }
    }

    static func suggestions(
        for input: String,
        history: [String],
        fileModeEnabled: Bool,
        directoryModeEnabled: Bool
    ) -> [CommandSuggestion] {
        pathSuggestions(
            for: input,
            fileModeEnabled: fileModeEnabled,
            directoryModeEnabled: directoryModeEnabled
        ) + historySuggestions(
            for: input,
            history: history,
            fileModeEnabled: fileModeEnabled,
            directoryModeEnabled: directoryModeEnabled
        )
    }

    private static func historySuggestions(
        for input: String,
        history: [String],
        fileModeEnabled: Bool,
        directoryModeEnabled: Bool
    ) -> [CommandSuggestion] {
        let query = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = query.isEmpty
            ? history
            : history.filter { $0.localizedCaseInsensitiveContains(query) }

        return matches
            .filter { isAllowedHistorySuggestion($0, fileModeEnabled: fileModeEnabled, directoryModeEnabled: directoryModeEnabled) }
            .map { CommandSuggestion(value: $0, kind: .history) }
    }

    private static func pathSuggestions(
        for input: String,
        fileModeEnabled: Bool,
        directoryModeEnabled: Bool
    ) -> [CommandSuggestion] {
        guard fileModeEnabled || directoryModeEnabled else { return [] }
        guard input.hasPrefix("/") || input == "~" || input.hasPrefix("~/") else { return [] }

        let parts = pathParts(for: input)
        let shouldShowHidden = parts.partial.hasPrefix(".")
        let options: FileManager.DirectoryEnumerationOptions = shouldShowHidden ? [] : [.skipsHiddenFiles]

        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: URL(fileURLWithPath: parts.directoryPath),
            includingPropertiesForKeys: [.isDirectoryKey],
            options: options
        ) else {
            return []
        }

        return contents
            .filter { parts.partial.isEmpty || hasCaseInsensitivePrefix($0.lastPathComponent, parts.partial) }
            .filter { url in
                let isDirectory = isDirectory(url)
                return isDirectory ? directoryModeEnabled : fileModeEnabled
            }
            .sorted { lhs, rhs in
                let lhsIsDirectory = isDirectory(lhs)
                let rhsIsDirectory = isDirectory(rhs)
                if lhsIsDirectory != rhsIsDirectory { return lhsIsDirectory }
                return lhs.lastPathComponent.localizedCaseInsensitiveCompare(rhs.lastPathComponent) == .orderedAscending
            }
            .map { url in
                let isDirectory = isDirectory(url)
                let separator = parts.displayDirectory.hasSuffix("/") ? "" : "/"
                return CommandSuggestion(
                    value: "\(parts.displayDirectory)\(separator)\(url.lastPathComponent)",
                    kind: isDirectory ? .directory : .file
                )
            }
    }

    private static func pathParts(for input: String) -> (directoryPath: String, displayDirectory: String, partial: String) {
        if input == "~" {
            return (FileManager.default.homeDirectoryForCurrentUser.path, "~", "")
        }

        let expandedInput = (input as NSString).expandingTildeInPath

        if input.hasSuffix("/") {
            return (expandedInput, input, "")
        }

        var displayDirectory = (input as NSString).deletingLastPathComponent
        if displayDirectory.isEmpty {
            displayDirectory = "/"
        }

        return (
            (expandedInput as NSString).deletingLastPathComponent,
            displayDirectory,
            (input as NSString).lastPathComponent
        )
    }

    private static func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
    }

    private static func isAllowedHistorySuggestion(
        _ value: String,
        fileModeEnabled: Bool,
        directoryModeEnabled: Bool
    ) -> Bool {
        guard value.hasPrefix("/") || value == "~" || value.hasPrefix("~/") else { return true }

        var isDir: ObjCBool = false
        let path = (value as NSString).expandingTildeInPath
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir) else { return true }

        return isDir.boolValue ? directoryModeEnabled : fileModeEnabled
    }

    private static func hasCaseInsensitivePrefix(_ value: String, _ prefix: String) -> Bool {
        value.range(of: prefix, options: [.caseInsensitive, .anchored]) != nil
    }
}
