import AppKit
import RunCore

final class SuggestionRowView: NSTableRowView {
    override func drawSelection(in dirtyRect: NSRect) {
        guard selectionHighlightStyle != .none else { return }

        let selectionRect = bounds.insetBy(dx: 4, dy: 1)
        NSColor.controlAccentColor.setFill()
        selectionRect.fill()
    }
}

final class SuggestionTableView: NSTableView {
    var onHoverRow: ((Int) -> Void)?
    var suggestionStyle = SuggestionStyle(query: "", boldCompletion: true, ellipsisMode: .middle)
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

final class SuggestionCellView: NSTableCellView {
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

    func configure(with suggestion: CommandSuggestion, style: SuggestionStyle) {
        let image = NSImage(systemSymbolName: suggestion.kind.systemImageName, accessibilityDescription: nil)
        image?.isTemplate = true
        iconView.image = image
        titleField.lineBreakMode = style.ellipsisMode.nsLineBreakMode
        titleField.attributedStringValue = attributedTitle(suggestion.value, style: style)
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
        removeButton.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: String(localized: "Remove from history", comment: "Accessibility label of the button that deletes a suggestion from the command history"))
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

    private func attributedTitle(_ value: String, style: SuggestionStyle) -> NSAttributedString {
        let font = NSFont.systemFont(ofSize: 12)
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineBreakMode = style.ellipsisMode.nsLineBreakMode
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .paragraphStyle: paragraphStyle,
        ]
        let title = NSMutableAttributedString(string: value, attributes: attributes)

        guard style.boldCompletion,
              !style.query.isEmpty,
              value.range(of: style.query, options: [.caseInsensitive, .anchored]) != nil else {
            return title
        }

        let prefixLength = style.query.utf16.count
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

private extension CommandSuggestion.Kind {
    var systemImageName: String {
        switch self {
        case .history: "clock"
        case .directory: "folder"
        case .file: "doc"
        }
    }
}
