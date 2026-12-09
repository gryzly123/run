import Testing
@testable import RunCore

@Suite struct SuggestionListTests {
    private func list(count: Int = 3, selecting index: Int? = nil) -> SuggestionList {
        var list = SuggestionList()
        list.update(query: "typed", suggestions: (0..<count).map { CommandSuggestion(value: "s\($0)", kind: .history) }, keepingSelection: false)
        list.select(index)
        return list
    }

    private func move(from selectedIndex: Int?, by offset: Int, count: Int = 3) -> Int? {
        var list = list(count: count, selecting: selectedIndex)
        _ = list.moveSelection(by: offset, currentText: "typed")
        return list.selectedIndex
    }

    // MARK: Moving the selection

    @Test func downFromNothingSelectsFirst() {
        #expect(move(from: nil, by: 1) == 0)
    }

    @Test func upFromNothingSelectsLast() {
        #expect(move(from: nil, by: -1) == 2)
    }

    @Test func downMovesToNext() {
        #expect(move(from: 0, by: 1) == 1)
    }

    @Test func downFromLastReturnsToNothingSelected() {
        #expect(move(from: 2, by: 1) == nil)
    }

    @Test func upFromFirstReturnsToNothingSelected() {
        #expect(move(from: 0, by: -1) == nil)
    }

    @Test func singleSuggestionTogglesBetweenItAndNothing() {
        #expect(move(from: nil, by: 1, count: 1) == 0)
        #expect(move(from: 0, by: 1, count: 1) == nil)
    }

    @Test func emptyListSelectsNothingAndRemembersNoText() {
        var list = list(count: 0)
        #expect(list.moveSelection(by: 1, currentText: "typed") == nil)
        #expect(list.selectedIndex == nil)
        #expect(list.textBeforeNavigation == nil)
    }

    @Test func movingReturnsTheTextToShow() {
        var list = list()
        #expect(list.moveSelection(by: 1, currentText: "typed") == "s0")
        #expect(list.moveSelection(by: -1, currentText: "s0") == "typed")
    }

    // MARK: Remembering typed text

    @Test func remembersTextFromFirstMoveOnly() {
        var list = list()
        _ = list.moveSelection(by: 1, currentText: "typed")
        _ = list.moveSelection(by: 1, currentText: "s0")
        #expect(list.textBeforeNavigation == "typed")
    }

    @Test func finishingNavigationForgetsText() {
        var list = list()
        _ = list.moveSelection(by: 1, currentText: "typed")
        list.finishNavigation()
        #expect(list.textBeforeNavigation == nil)

        _ = list.moveSelection(by: 1, currentText: "retyped")
        #expect(list.textBeforeNavigation == "retyped")
    }

    // MARK: Updating

    @Test func updateKeepsTheHighlightOnlyWhenAskedAndInRange() {
        var list = list(selecting: 2)
        list.update(query: "typed", suggestions: Array(list.suggestions.prefix(3)), keepingSelection: true)
        #expect(list.selectedIndex == 2)
        list.update(query: "typed", suggestions: Array(list.suggestions.prefix(2)), keepingSelection: true)
        #expect(list.selectedIndex == nil)
        list.select(1)
        list.update(query: "other", suggestions: list.suggestions, keepingSelection: false)
        #expect(list.selectedIndex == nil)
    }

    @Test func removingTheLastSuggestionHighlightsNothing() {
        var list = list(count: 1, selecting: 0)
        list.update(afterRemovingAt: 0, suggestions: [])
        #expect(list.selectedIndex == nil)
    }

    // MARK: Selection after removing a suggestion

    @Test(arguments: [
        (nil, 1, 3, nil),
        (2, 0, 3, 1),
        (2, 2, 2, 1),
        (1, 1, 3, 1),
        (0, 2, 3, 0),
        (4, nil, 3, 2),
        (1, nil, 3, 1),
    ] as [(Int?, Int?, Int, Int?)])
    func selectionAfterRemoving(previousSelection: Int?, removedIndex: Int?, remainingCount: Int, expected: Int?) {
        #expect(SuggestionList.selectionAfterRemoving(
            at: removedIndex,
            previousSelection: previousSelection,
            remainingCount: remainingCount
        ) == expected)
    }
}
