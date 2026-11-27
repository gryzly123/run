import AppKit
import Observation
import SwiftUI
import RunCore

final class RunWindowController: NSWindowController {
    private let history = HistoryStore.shared
    private var runView: RunViewProxy?
    private var modifierFlagsMonitor: Any?
    private var backdropView: WindowBackdropView?
    private var measuredContentHeight: CGFloat?
    var onClose: (() -> Void)?

    private static let minWidth: CGFloat = 380
    private static let maxWidth: CGFloat = 800
    private static let initialWindowHeight: CGFloat = 165

    static func makeAndShow(onClose: @escaping () -> Void) -> RunWindowController {
        let controller = RunWindowController()
        controller.onClose = onClose
        if AppSettings.shared.prefillLastCommand, let last = HistoryStore.shared.newestFirstEntries.first {
            controller.runView?.command = last
        }
        controller.showAndFocus()
        return controller
    }

    init() {
        let savedWidth = AppSettings.shared.runWindowWidth

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: savedWidth, height: Self.initialWindowHeight),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        window.title = AppSettings.shared.windowTitle
        window.minSize = NSSize(width: Self.minWidth, height: Self.initialWindowHeight)
        window.maxSize = NSSize(width: Self.maxWidth, height: Self.initialWindowHeight)
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.isReleasedWhenClosed = false
        // participatesInCycle: visible in Mission Control, DockDoor, Cmd-Tab
        window.collectionBehavior = [.managed, .moveToActiveSpace, .participatesInCycle]

        super.init(window: window)

        window.delegate = self

        let proxy = RunViewProxy()
        self.runView = proxy

        let rootView = RunView(
            proxy: proxy,
            history: history,
            titleBarHeight: window.frame.height - window.contentLayoutRect.height,
            onRun: { [weak self] command, launchingNewAppInstance in
                self?.execute(command, launchingNewAppInstance: launchingNewAppInstance)
            },
            onCancel: { [weak self] in self?.close() },
            onBrowse: { [weak self] in self?.browse() },
            onContentHeightChange: { [weak self] contentHeight in
                self?.contentHeightDidChange(contentHeight)
            }
        )

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.sizingOptions = []
        hostingView.safeAreaRegions = []
        let backdropView = WindowBackdropView(content: hostingView)
        self.backdropView = backdropView
        window.contentView = backdropView

        applyWindowStyle()
        window.layoutIfNeeded()
        fitWindowHeightToMeasuredContent()
        window.layoutIfNeeded()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applyWindowStyle),
            name: AppSettings.appearanceSettingsChanged,
            object: nil
        )

        modifierFlagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak proxy] event in
            proxy?.isShiftHeld = event.modifierFlags.contains(.shift)
            return event
        }
    }

    deinit {
        if let modifierFlagsMonitor {
            NSEvent.removeMonitor(modifierFlagsMonitor)
        }
        NotificationCenter.default.removeObserver(self)
        window?.delegate = nil
    }

    @objc private func applyWindowStyle() {
        guard let window else { return }
        let settings = AppSettings.shared
        window.appearance = settings.appearanceMode.nsAppearance
        window.title = settings.windowTitle

        let isTranslucent = settings.liquidGlassEnabled
        window.titlebarAppearsTransparent = isTranslucent
        window.backgroundColor = isTranslucent ? .clear : .windowBackgroundColor
        window.isOpaque = !isTranslucent
        backdropView?.isGlass = isTranslucent
    }

    private func contentHeightDidChange(_ contentHeight: CGFloat) {
        measuredContentHeight = contentHeight
        DispatchQueue.main.async { [weak self] in
            self?.fitWindowHeightToMeasuredContent()
        }
    }

    private func fitWindowHeightToMeasuredContent() {
        guard let measuredContentHeight else { return }
        fitWindowHeight(toContentHeight: measuredContentHeight)
    }

    private func fitWindowHeight(toContentHeight contentHeight: CGFloat) {
        guard let window else { return }
        let fittedHeight = ceil(contentHeight)
        window.minSize.height = fittedHeight
        window.maxSize.height = fittedHeight

        var frame = window.frame
        guard frame.height != fittedHeight else { return }
        frame.origin.y += frame.height - fittedHeight
        frame.size.height = fittedHeight
        window.setFrame(frame, display: true)
    }

    required init?(coder: NSCoder) { nil }

    func focusInput() {
        runView?.triggerFocus()
    }

    func showAndFocus() {
        guard let window else { return }

        if !window.isVisible {
            placeOnActiveScreen()
        }
        showWindow(nil)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        focusInput()
    }

    /// Moves the window to where the placement setting puts it, on the screen the user is working on.
    func placeOnActiveScreen() {
        guard let window, let screen = NSScreen.main ?? window.screen ?? NSScreen.screens.first else { return }
        let settings = AppSettings.shared
        let origin = settings.windowPlacement.origin(
            forWindowSize: window.frame.size,
            in: screen.visibleFrame,
            restoring: settings.lastWindowPosition
        )
        window.setFrameOrigin(origin)
    }

    private func saveWindowPosition() {
        guard let window, let screen = window.screen else { return }
        AppSettings.shared.lastWindowPosition = RelativeWindowPosition(of: window.frame, in: screen.visibleFrame)
    }

    private func execute(_ command: String, launchingNewAppInstance: Bool) {
        do {
            try CommandDispatcher.run(command, launchingNewAppInstance: launchingNewAppInstance)
            history.add(command)
            close()
        } catch {
            presentError(error)
        }
    }

    private func browse() {
        guard let window else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.runView?.setCommand(url.path)
        }
    }
}

extension RunWindowController: NSWindowDelegate {
    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        NSSize(
            width: frameSize.width.clamped(to: Self.minWidth...Self.maxWidth),
            height: frameSize.height
        )
    }

    func windowDidBecomeKey(_ notification: Notification) {
        runView?.isShiftHeld = NSEvent.modifierFlags.contains(.shift)
    }

    func windowDidResignKey(_ notification: Notification) {
        runView?.isShiftHeld = false
    }

    func windowWillClose(_ notification: Notification) {
        if let width = window?.frame.size.width {
            AppSettings.shared.runWindowWidth = width
        }
        saveWindowPosition()
        onClose?()
    }
}

@Observable
final class RunViewProxy {
    var focusTrigger: Int = 0
    var isShiftHeld = false
    var command: String = "" {
        didSet { visibleCommand = command }
    }
    @ObservationIgnored var visibleCommand: String = "" {
        didSet { updateCommandToSummarize() }
    }
    @ObservationIgnored private var isSuggestionListVisible = false
    private(set) var commandToSummarize: String = ""

    func triggerFocus() {
        DispatchQueue.main.async { self.focusTrigger += 1 }
    }

    func setCommand(_ value: String) {
        DispatchQueue.main.async { self.command = value }
    }

    func setPreviewCommand(_ value: String) {
        visibleCommand = value
    }

    func setSuggestionListVisible(_ isVisible: Bool) {
        isSuggestionListVisible = isVisible
        updateCommandToSummarize()
    }

    private func updateCommandToSummarize() {
        guard !isSuggestionListVisible, commandToSummarize != visibleCommand else { return }
        commandToSummarize = visibleCommand
    }
}
