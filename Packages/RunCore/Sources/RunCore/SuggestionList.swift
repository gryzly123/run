/// The state of the suggestion list under the command field: the query, its suggestions, which row is highlighted,
/// and what the user had typed before the arrow keys moved into the list, so that it can be restored.
public struct SuggestionList: Equatable {
    public private(set) var query = ""
    public private(set) var suggestions: [CommandSuggestion] = []
    public private(set) var selectedIndex: Int?
    public private(set) var textBeforeNavigation: String?

    public init() {}

    public var selectedSuggestion: CommandSuggestion? {
        selectedIndex.map { suggestions[$0] }
    }

    /// Replaces the suggestions with those for `query`. The highlight stays on its row if `keepingSelection`
    /// and the row still exists; otherwise nothing is highlighted.
    public mutating func update(query: String, suggestions: [CommandSuggestion], keepingSelection: Bool) {
        self.query = query
        self.suggestions = suggestions
        if !keepingSelection {
            selectedIndex = nil
        }
        select(selectedIndex)
    }

    /// Replaces the suggestions after the one at `removedIndex` was removed, keeping the highlight on the
    /// suggestion it was on, or on the one that took the removed one's place.
    public mutating func update(afterRemovingAt removedIndex: Int?, suggestions: [CommandSuggestion]) {
        let previousSelection = selectedIndex
        self.suggestions = suggestions
        selectedIndex = Self.selectionAfterRemoving(at: removedIndex, previousSelection: previousSelection, remainingCount: suggestions.count)
    }

    /// Moves the highlight by `offset`, wrapping around through a "nothing highlighted" slot after the last row.
    /// The first move remembers `currentText`. Returns the text to show: the highlighted suggestion, or the remembered
    /// text once nothing is highlighted; `nil` when there is nothing to move through.
    public mutating func moveSelection(by offset: Int, currentText: String) -> String? {
        guard !suggestions.isEmpty else { return nil }
        if textBeforeNavigation == nil {
            textBeforeNavigation = currentText
        }

        let slotCount = suggestions.count + 1
        let nothingSelectedSlot = suggestions.count
        let currentSlot = selectedIndex ?? nothingSelectedSlot
        let nextSlot = ((currentSlot + offset) % slotCount + slotCount) % slotCount
        selectedIndex = nextSlot == nothingSelectedSlot ? nil : nextSlot
        return selectedSuggestion?.value ?? textBeforeNavigation
    }

    /// Highlights the row at `index`, or nothing when it is `nil` or out of range.
    public mutating func select(_ index: Int?) {
        selectedIndex = index.flatMap { suggestions.indices.contains($0) ? $0 : nil }
    }

    /// Forgets the text typed before navigating: what the field shows now counts as typed.
    public mutating func finishNavigation() {
        textBeforeNavigation = nil
    }

    static func selectionAfterRemoving(at removedIndex: Int?, previousSelection: Int?, remainingCount: Int) -> Int? {
        guard let previousSelection, remainingCount > 0 else { return nil }
        let lastIndex = remainingCount - 1
        guard let removedIndex else { return min(previousSelection, lastIndex) }

        if previousSelection == removedIndex { return min(previousSelection, lastIndex) }
        if previousSelection > removedIndex { return previousSelection - 1 }
        return previousSelection
    }
}
