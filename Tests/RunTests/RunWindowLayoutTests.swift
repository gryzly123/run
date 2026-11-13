import AppKit
import SwiftUI
import Testing
@testable import Run

@MainActor
@Suite(.serialized) struct RunWindowLayoutTests {
    private func withFreshWindow(liquidGlassEnabled: Bool, _ body: (NSWindow) -> Void) {
        let settings = AppSettings.shared
        let previousLiquidGlassEnabled = settings.liquidGlassEnabled
        settings.liquidGlassEnabled = liquidGlassEnabled
        defer { settings.liquidGlassEnabled = previousLiquidGlassEnabled }

        let controller = RunWindowController()
        guard let window = controller.window else {
            Issue.record("The controller has no window")
            return
        }
        defer { window.close() }
        window.layoutIfNeeded()
        body(window)
    }

    private func hostingViewFrameInWindow(_ window: NSWindow) -> NSRect? {
        guard let contentView = window.contentView else { return nil }
        var pendingViews = [contentView]
        while let view = pendingViews.popLast() {
            if view is NSHostingView<RunView> {
                return view.convert(view.bounds, to: nil)
            }
            pendingViews.append(contentsOf: view.subviews)
        }
        return nil
    }

    @Test(arguments: [true, false])
    func contentFillsFreshWindowAfterHeightIsFitted(liquidGlassEnabled: Bool) {
        withFreshWindow(liquidGlassEnabled: liquidGlassEnabled) { window in
            #expect(hostingViewFrameInWindow(window) == NSRect(origin: .zero, size: window.frame.size))
        }
    }

    @Test func freshWindowIsShorterWithButtonsHidden() {
        let settings = AppSettings.shared
        let previousShowButtons = settings.showButtons
        defer { settings.showButtons = previousShowButtons }

        var heightWithButtons: CGFloat = 0
        var heightWithoutButtons: CGFloat = 0
        settings.showButtons = true
        withFreshWindow(liquidGlassEnabled: true) { heightWithButtons = $0.frame.height }
        settings.showButtons = false
        withFreshWindow(liquidGlassEnabled: true) { heightWithoutButtons = $0.frame.height }

        #expect(heightWithoutButtons < heightWithButtons)
    }

    @Test func freshWindowIsTallerWithExpansionSummaryShown() {
        let settings = AppSettings.shared
        let previousShowExpansionSummary = settings.showExpansionSummary
        defer { settings.showExpansionSummary = previousShowExpansionSummary }

        var heightWithoutSummary: CGFloat = 0
        var heightWithSummary: CGFloat = 0
        settings.showExpansionSummary = false
        withFreshWindow(liquidGlassEnabled: true) { heightWithoutSummary = $0.frame.height }
        settings.showExpansionSummary = true
        withFreshWindow(liquidGlassEnabled: true) { heightWithSummary = $0.frame.height }

        #expect(heightWithSummary > heightWithoutSummary)
    }
}
