import AppKit
import RunCore

struct SuggestionStyle {
    var query: String
    var boldCompletion: Bool
    var ellipsisMode: SuggestionEllipsisMode
}

protocol SuggestionPopupDelegate: AnyObject {
    func suggestionPopupDidChoose(_ suggestion: CommandSuggestion)
    /// The highlighted row changed, by the pointer or because the controller was told to highlight it.
    func suggestionPopupSelectionDidChange(to index: Int)
    func suggestionPopupDidRequestRemoval(_ suggestion: CommandSuggestion)
}

final class SuggestionPopupController: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    weak var delegate: SuggestionPopupDelegate?
    var onVisibilityChange: (Bool) -> Void = { _ in }

    private let window: NSWindow
    private let contentView = NSVisualEffectView()
    private let scrollView = NSScrollView()
    private let tableView = SuggestionTableView()
    private var suggestions: [CommandSuggestion] = []
    private var currentSelectedIndex: Int?
    private var isScrollToSelectionScheduled = false
    private var localMouseDownMonitor: Any?
    private var globalMouseDownMonitor: Any?
    private weak var anchorView: NSView?

    private var selectedSuggestion: CommandSuggestion? {
        guard let currentSelectedIndex, suggestions.indices.contains(currentSelectedIndex) else { return nil }
        return suggestions[currentSelectedIndex]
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
        style: SuggestionStyle,
        relativeTo anchorView: NSView,
        parentWindow: NSWindow
    ) {
        let wasVisible = isVisible
        self.anchorView = anchorView
        update(suggestions: suggestions, selectedIndex: selectedIndex, style: style)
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
        if !wasVisible { onVisibilityChange(true) }
    }

    func applyAppearance(from parentWindow: NSWindow) {
        window.appearance = parentWindow.effectiveAppearance
        contentView.layer?.borderColor = window.effectiveAppearance.resolvedCGColor(.separatorColor)
        tableView.reloadData()
        if let currentSelectedIndex {
            select(index: currentSelectedIndex)
        }
    }

    func update(suggestions: [CommandSuggestion], selectedIndex: Int?, style: SuggestionStyle) {
        self.suggestions = suggestions
        tableView.suggestionStyle = style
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
        scheduleSelectionScroll()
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

    func deselect() {
        currentSelectedIndex = nil
        tableView.deselectAll(nil)
        updateVisibleSelectionState()
    }

    func hide() {
        currentSelectedIndex = nil
        removeMouseDownMonitors()
        let wasVisible = isVisible
        window.orderOut(nil)
        window.parent?.removeChildWindow(window)
        if wasVisible { onVisibilityChange(false) }
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        suggestions.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard suggestions.indices.contains(row) else { return nil }
        let identifier = NSUserInterfaceItemIdentifier("SuggestionCell")
        let cell = tableView.makeView(withIdentifier: identifier, owner: self) as? SuggestionCellView
            ?? SuggestionCellView()
        cell.identifier = identifier
        cell.configure(with: suggestions[row], style: self.tableView.suggestionStyle)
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
        if let currentSelectedIndex {
            delegate?.suggestionPopupSelectionDidChange(to: currentSelectedIndex)
        }
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        SuggestionRowView()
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
        tableView.setAccessibilityIdentifier(UITestingContract.suggestionListIdentifier)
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

    private func scheduleSelectionScroll() {
        guard !isScrollToSelectionScheduled else { return }

        isScrollToSelectionScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isScrollToSelectionScheduled = false
            guard let index = self.currentSelectedIndex, self.suggestions.indices.contains(index) else { return }
            self.tableView.layoutSubtreeIfNeeded()
            self.tableView.scrollRowToVisible(index)
            self.updateVisibleSelectionState()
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
