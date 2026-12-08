import AppKit
import RunCore
import SwiftUI
import Testing
@testable import Run

@MainActor
@Suite struct RunWindowLayoutTests {
    private let environment = AppEnvironment.isolated()
    private var settings: AppSettings { environment.settings }

    private func withFreshWindow(liquidGlassEnabled: Bool, _ body: (NSWindow) -> Void) {
        settings.liquidGlassEnabled = liquidGlassEnabled
        let controller = RunWindowController(environment: environment)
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
        var heightWithButtons: CGFloat = 0
        var heightWithoutButtons: CGFloat = 0
        settings.showButtons = true
        withFreshWindow(liquidGlassEnabled: true) { heightWithButtons = $0.frame.height }
        settings.showButtons = false
        withFreshWindow(liquidGlassEnabled: true) { heightWithoutButtons = $0.frame.height }

        #expect(heightWithoutButtons < heightWithButtons)
    }

    @Test func freshWindowIsTallerWithExpansionSummaryShown() {
        var heightWithoutSummary: CGFloat = 0
        var heightWithSummary: CGFloat = 0
        settings.showExpansionSummary = false
        withFreshWindow(liquidGlassEnabled: true) { heightWithoutSummary = $0.frame.height }
        settings.showExpansionSummary = true
        withFreshWindow(liquidGlassEnabled: true) { heightWithSummary = $0.frame.height }

        #expect(heightWithSummary > heightWithoutSummary)
    }

    // MARK: Title

    @Test func titleFollowsTheSettingWhileTheWindowIsOpen() async throws {
        settings.customWindowTitle = ""
        let controller = RunWindowController(environment: environment)
        let window = try #require(controller.window)
        defer { window.close() }

        #expect(window.title == "Run")
        settings.customWindowTitle = "Launcher"
        await settleMainQueue()
        #expect(window.title == "Launcher")
        settings.customWindowTitle = " "
        await settleMainQueue()
        #expect(window.title == "Run")
    }

    // MARK: Placement

    @Test(arguments: WindowPlacementMode.allCases)
    func windowIsPlacedOnTheActiveScreenAsSet(placement: WindowPlacementMode) throws {
        let screen = try #require(NSScreen.main ?? NSScreen.screens.first)
        settings.windowPlacement = placement
        settings.lastWindowPosition = RelativeWindowPosition(x: 0.2, y: 0.3)

        let controller = RunWindowController(environment: environment)
        let window = try #require(controller.window)
        defer { window.close() }
        controller.placeOnActiveScreen()

        let expectedOrigin = placement.origin(
            forWindowSize: window.frame.size,
            in: screen.visibleFrame,
            restoring: settings.lastWindowPosition
        )
        #expect(window.frame.origin == expectedOrigin)
        #expect(screen.visibleFrame.contains(window.frame))
    }

    @Test func closingRemembersThePositionRelativeToTheScreen() throws {
        let screen = try #require(NSScreen.main ?? NSScreen.screens.first)

        let controller = RunWindowController(environment: environment)
        let window = try #require(controller.window)
        let visibleFrame = screen.visibleFrame
        window.setFrameOrigin(NSPoint(x: visibleFrame.maxX - window.frame.width, y: visibleFrame.minY))
        window.close()

        #expect(settings.lastWindowPosition == RelativeWindowPosition(x: 1, y: 0))
    }

    // MARK: Glass

    @Test func commandTextUsesOrdinaryColorsOnGlass() throws {
        withFreshWindow(liquidGlassEnabled: true) { window in
            guard let textField = Self.firstView(of: NonVibrantTextField.self, in: window.contentView) else {
                Issue.record("The window has no command text field")
                return
            }
            let appearanceName = textField.effectiveAppearance.name
            #expect(![NSAppearance.Name.vibrantLight, .vibrantDark].contains(appearanceName), "Text field appearance: \(appearanceName.rawValue)")
        }
    }

    private static func firstView<View: NSView>(of type: View.Type, in root: NSView?) -> View? {
        guard let root else { return nil }
        if let view = root as? View { return view }
        return root.subviews.lazy.compactMap { firstView(of: type, in: $0) }.first
    }
}
