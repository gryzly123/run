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
            #expect(harness.reportedText == "alpha")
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
            #expect(harness.reportedText == "alpha")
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

            harness.setText("/Applications")

            #expect(harness.visibleText == "/Applications")
            #expect(harness.reportedText == "/Applications")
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
            #expect(harness.reportedText == "alpha-two")
            #expect(harness.submittedTexts.isEmpty)
        }
    }

    @Test func tabAcceptsFirstSuggestionWhenNothingIsHighlighted() {
        withHarness { harness in
            harness.type("alpha")
            harness.pressTab()

            #expect(!harness.isSuggestionListVisible)
            #expect(harness.visibleText == "alpha-one")
            #expect(harness.reportedText == "alpha-one")
            #expect(harness.submittedTexts.isEmpty)
        }
    }

    @Test func tabOnClosedListLeavesTextUntouched() {
        withHarness { harness in
            harness.type("zzz")
            harness.pressTab()

            #expect(harness.visibleText == "zzz")
            #expect(harness.reportedText == "zzz")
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
            #expect(harness.reportedText == "alpha")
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
            #expect(harness.reportedText == "alpha-one")
            #expect(harness.submittedTexts == ["alpha-one"])
        }
    }

    @Test func enterSubmitsTypedTextWhenNothingIsHighlighted() {
        withHarness { harness in
            harness.type("alpha")
            harness.pressEnter()

            #expect(!harness.isSuggestionListVisible)
            #expect(harness.reportedText == "alpha")
            #expect(harness.submittedTexts == ["alpha"])
        }
    }

    // MARK: Removing history

    @Test func forwardDeleteRemovesHighlightedHistoryAndHighlightsTheNextEntry() {
        withHarness { harness in
            harness.type("alpha")
            harness.pressArrowDown()
            harness.pressArrowDown()
            harness.pressForwardDelete()

            #expect(harness.removedHistoryEntries == ["alpha-two"])
            #expect(harness.suggestionCount == 2)
            #expect(harness.highlightedRow == 1)
            #expect(harness.visibleText == "alpha-three")
        }
    }

    @Test func removingTheOnlySuggestionClosesTheList() {
        withHarness { harness in
            harness.type("beta")
            harness.pressArrowDown()
            harness.pressForwardDelete()

            #expect(harness.removedHistoryEntries == ["beta"])
            #expect(!harness.isSuggestionListVisible)
            #expect(harness.visibleText == "beta")
        }
    }
}
