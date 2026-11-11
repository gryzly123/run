import Testing
@testable import RunCore

@Suite struct SuggestionNavigatorTests {
    func move(from selectedIndex: Int?, by offset: Int, count: Int = 3) -> Int? {
        var navigator = SuggestionNavigator()
        return navigator.moveSelection(from: selectedIndex, by: offset, suggestionCount: count, currentText: "typed")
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
        var navigator = SuggestionNavigator()
        #expect(navigator.moveSelection(from: nil, by: 1, suggestionCount: 0, currentText: "typed") == nil)
        #expect(navigator.textBeforeNavigation == nil)
    }

    // MARK: Remembering typed text

    @Test func remembersTextFromFirstMoveOnly() {
        var navigator = SuggestionNavigator()
        _ = navigator.moveSelection(from: nil, by: 1, suggestionCount: 3, currentText: "typed")
        _ = navigator.moveSelection(from: 0, by: 1, suggestionCount: 3, currentText: "first suggestion")
        #expect(navigator.textBeforeNavigation == "typed")
    }

    @Test func finishingNavigationForgetsText() {
        var navigator = SuggestionNavigator()
        _ = navigator.moveSelection(from: nil, by: 1, suggestionCount: 3, currentText: "typed")
        navigator.finishNavigation()
        #expect(navigator.textBeforeNavigation == nil)

        _ = navigator.moveSelection(from: nil, by: 1, suggestionCount: 3, currentText: "retyped")
        #expect(navigator.textBeforeNavigation == "retyped")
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
        #expect(SuggestionNavigator.selectionAfterRemoving(
            at: removedIndex,
            previousSelection: previousSelection,
            remainingCount: remainingCount
        ) == expected)
    }
}
