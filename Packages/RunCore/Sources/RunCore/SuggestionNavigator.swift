/// Arrow-key navigation through a suggestion list that wraps around through a "nothing selected" slot,
/// remembering what the user typed so it can be restored.
public struct SuggestionNavigator {
    public private(set) var textBeforeNavigation: String?

    public init() {}

    public mutating func moveSelection(from selectedIndex: Int?, by offset: Int, suggestionCount: Int, currentText: String) -> Int? {
        guard suggestionCount > 0 else { return nil }

        if textBeforeNavigation == nil {
            textBeforeNavigation = currentText
        }

        let slotCount = suggestionCount + 1
        let nothingSelectedSlot = suggestionCount
        let currentSlot = selectedIndex ?? nothingSelectedSlot
        let nextSlot = ((currentSlot + offset) % slotCount + slotCount) % slotCount
        return nextSlot == nothingSelectedSlot ? nil : nextSlot
    }

    public mutating func finishNavigation() {
        textBeforeNavigation = nil
    }

    public static func selectionAfterRemoving(at removedIndex: Int?, previousSelection: Int?, remainingCount: Int) -> Int? {
        guard let previousSelection else { return nil }
        let lastIndex = remainingCount - 1
        guard let removedIndex else { return min(previousSelection, lastIndex) }

        if previousSelection == removedIndex { return min(previousSelection, lastIndex) }
        if previousSelection > removedIndex { return previousSelection - 1 }
        return previousSelection
    }
}
