import AppKit
import Observation
import SwiftUI
import RunCore

final class RunWindowController: NSWindowController {
    private let environment: AppEnvironment
    private var settings: AppSettings { environment.settings }
    private let proxy = RunViewProxy()
    private let commandField = CommandFieldView()
    private var modifierFlagsMonitor: Any?
    private var backdropView: WindowBackdropView?
    private var measuredContentHeight: CGFloat?
    var onClose: (() -> Void)?

    private static let minWidth: CGFloat = 380
    private static let maxWidth: CGFloat = 800
    private static let initialWindowHeight: CGFloat = 165

    static func makeAndShow(environment: AppEnvironment, onClose: @escaping () -> Void) -> RunWindowController {
        let controller = RunWindowController(environment: environment)
        controller.onClose = onClose
        if environment.settings.prefillLastCommand, let last = environment.history.newestFirstEntries.first {
            controller.commandField.setText(last)
        }
        controller.showAndFocus()
        return controller
    }

    init(environment: AppEnvironment) {
        self.environment = environment
        let savedWidth = environment.settings.runWindowWidth

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: savedWidth, height: Self.initialWindowHeight),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        window.minSize = NSSize(width: Self.minWidth, height: Self.initialWindowHeight)
        window.maxSize = NSSize(width: Self.maxWidth, height: Self.initialWindowHeight)
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.isReleasedWhenClosed = false
        // participatesInCycle: visible in Mission Control, DockDoor, Cmd-Tab
        window.collectionBehavior = [.managed, .moveToActiveSpace, .participatesInCycle]

        super.init(window: window)

        window.delegate = self

        commandField.onTextChange = { [proxy] text in proxy.setCommand(text) }
        commandField.onRemoveHistory = environment.history.remove
        commandField.onSubmit = { [weak self] text in self?.run(text) }
        commandField.onCancel = { [weak self] in self?.close() }

        let rootView = RunView(
            environment: environment,
            proxy: proxy,
            commandField: commandField,
            titleBarHeight: window.frame.height - window.contentLayoutRect.height,
            onRun: { [weak self] in
                guard let self else { return }
                run(commandField.text)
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

        keepApplying(to: self) { $0.applyWindowStyle() }
        window.layoutIfNeeded()
        fitWindowHeightToMeasuredContent()
        window.layoutIfNeeded()

        modifierFlagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak proxy] event in
            proxy?.isShiftHeld = event.modifierFlags.contains(.shift)
            return event
        }
    }

    deinit {
        if let modifierFlagsMonitor {
            NSEvent.removeMonitor(modifierFlagsMonitor)
        }
        window?.delegate = nil
    }

    private func applyWindowStyle() {
        guard let window else { return }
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
        commandField.focus(selectAll: true)
    }

    func showAndFocus() {
        guard let window else { return }

        if !window.isVisible {
            placeOnActiveScreen()
            environment.refreshApps()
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
        let origin = settings.windowPlacement.origin(
            forWindowSize: window.frame.size,
            in: screen.visibleFrame,
            restoring: settings.lastWindowPosition
        )
        window.setFrameOrigin(origin)
    }

    private func saveWindowPosition() {
        guard let window, let screen = window.screen else { return }
        settings.lastWindowPosition = RelativeWindowPosition(of: window.frame, in: screen.visibleFrame)
    }

    /// Opens `text`, or a new instance of the app it names while Shift is held.
    private func run(_ text: String) {
        let command = text.trimmingCharacters(in: .whitespaces)
        guard !command.isEmpty else { return }
        let modifierFlags = NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags
        do {
            try environment.run(command, launchingNewAppInstance: modifierFlags.contains(.shift))
            environment.history.add(command)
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
            self?.commandField.setText(url.path)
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
        proxy.isShiftHeld = NSEvent.modifierFlags.contains(.shift)
    }

    func windowDidResignKey(_ notification: Notification) {
        proxy.isShiftHeld = false
    }

    func windowWillClose(_ notification: Notification) {
        if let width = window?.frame.size.width {
            settings.runWindowWidth = width
        }
        saveWindowPosition()
        onClose?()
    }
}

/// What the Run view shows that changes while the window is open.
@Observable
final class RunViewProxy {
    var isShiftHeld = false
    /// The command the expansion summary describes: what was typed or accepted, not a previewed suggestion.
    private(set) var command = ""

    func setCommand(_ command: String) {
        guard command != self.command else { return }
        self.command = command
    }
}
