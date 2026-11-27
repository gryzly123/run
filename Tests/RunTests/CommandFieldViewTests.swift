import AppKit
import Testing
@testable import Run

@MainActor
@Suite struct CommandFieldViewTests {
    private func withHarness(_ body: (CommandFieldHarness) -> Void) {
        let harness = CommandFieldHarness(history: ["alpha-one", "alpha-two", "alpha-three", "beta"])
        defer { harness.close() }
        body(harness)
    }

    // MARK: Appearance

    @Test func typedTextIsNotBlendedWithAGlassBackdrop() {
        withHarness { harness in
            harness.type("alpha")
            #expect(!harness.textAllowsVibrancy)
        }
    }

    // MARK: Opening the list

    @Test func typingShowsMatchingSuggestionsWithNothingHighlighted() {
        withHarness { harness in
            harness.type("alpha")

            #expect(harness.isSuggestionListVisible)
            #expect(harness.suggestionCount == 3)
            #expect(harness.highlightedRow == nil)
            #expect(harness.boundText == "alpha")
        }
    }

    @Test func reportsSuggestionListOpeningAndClosingOnce() {
        withHarness { harness in
            harness.type("alph")
            harness.type("alpha")
            harness.pressEscape()

            #expect(harness.reportedSuggestionListVisibilities == [true, false])
        }
    }

    @Test func arrowDownOnClosedListOpensItWithFirstRowHighlighted() {
        withHarness { harness in
            harness.pressArrowDown()

            #expect(harness.isSuggestionListVisible)
            #expect(harness.highlightedRow == 0)
            #expect(harness.visibleText == "alpha-one")
        }
    }

    @Test func arrowUpOnClosedListOpensItWithLastRowHighlighted() {
        withHarness { harness in
            harness.pressArrowUp()

            #expect(harness.isSuggestionListVisible)
            #expect(harness.highlightedRow == 3)
            #expect(harness.visibleText == "beta")
        }
    }

    // MARK: Navigating

    @Test func arrowDownPreviewsSuggestionWithoutCommittingIt() {
        withHarness { harness in
            harness.type("alpha")
            harness.pressArrowDown()
            harness.pressArrowDown()

            #expect(harness.highlightedRow == 1)
            #expect(harness.visibleText == "alpha-two")
            #expect(harness.boundText == "alpha")
        }
    }

    @Test func arrowDownPastLastRowRestoresTypedText() {
        withHarness { harness in
            harness.type("alpha")
            for _ in 0..<4 { harness.pressArrowDown() }

            #expect(harness.highlightedRow == nil)
            #expect(harness.visibleText == "alpha")
        }
    }

    @Test func rerenderWithUnchangedStateKeepsHighlightedSuggestion() {
        withHarness { harness in
            harness.type("alpha")
            harness.pressArrowDown()

            harness.rerender()

            #expect(harness.isSuggestionListVisible)
            #expect(harness.highlightedRow == 0)
            #expect(harness.visibleText == "alpha-one")
        }
    }

    @Test func externalTextChangeReplacesVisibleText() {
        withHarness { harness in
            harness.type("alpha")
            harness.pressArrowDown()

            harness.setBoundTextExternally("/Applications")

            #expect(harness.visibleText == "/Applications")
        }
    }

    // MARK: Tab

    @Test func tabAcceptsHighlightedSuggestion() {
        withHarness { harness in
            harness.type("alpha")
            harness.pressArrowDown()
            harness.pressArrowDown()
            harness.pressTab()

            #expect(!harness.isSuggestionListVisible)
            #expect(harness.visibleText == "alpha-two")
            #expect(harness.boundText == "alpha-two")
            #expect(harness.submitCount == 0)
        }
    }

    @Test func tabAcceptsFirstSuggestionWhenNothingIsHighlighted() {
        withHarness { harness in
            harness.type("alpha")
            harness.pressTab()

            #expect(!harness.isSuggestionListVisible)
            #expect(harness.visibleText == "alpha-one")
            #expect(harness.boundText == "alpha-one")
            #expect(harness.submitCount == 0)
        }
    }

    @Test func tabOnClosedListLeavesTextUntouched() {
        withHarness { harness in
            harness.type("zzz")
            harness.pressTab()

            #expect(harness.visibleText == "zzz")
            #expect(harness.boundText == "zzz")
        }
    }

    // MARK: Escape

    @Test func escapeOnOpenListRestoresTypedTextAndClosesList() {
        withHarness { harness in
            harness.type("alpha")
            harness.pressArrowDown()
            harness.pressEscape()

            #expect(!harness.isSuggestionListVisible)
            #expect(harness.visibleText == "alpha")
            #expect(harness.boundText == "alpha")
            #expect(harness.cancelCount == 0)
        }
    }

    @Test func escapeOnClosedListCancels() {
        withHarness { harness in
            harness.type("zzz")
            harness.pressEscape()

            #expect(harness.cancelCount == 1)
        }
    }

    // MARK: Enter

    @Test func enterSubmitsHighlightedSuggestion() {
        withHarness { harness in
            harness.type("alpha")
            harness.pressArrowDown()
            harness.pressEnter()

            #expect(!harness.isSuggestionListVisible)
            #expect(harness.boundText == "alpha-one")
            #expect(harness.submitCount == 1)
        }
    }

    @Test func enterSubmitsTypedTextWhenNothingIsHighlighted() {
        withHarness { harness in
            harness.type("alpha")
            harness.pressEnter()

            #expect(!harness.isSuggestionListVisible)
            #expect(harness.boundText == "alpha")
            #expect(harness.submitCount == 1)
        }
    }
}
