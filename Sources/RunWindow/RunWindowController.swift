import AppKit
import Observation
import SwiftUI
import RunCore

final class RunWindowController: NSWindowController {
    private let history = HistoryStore.shared
    private var runView: RunViewProxy?
    private var modifierFlagsMonitor: Any?
    var onClose: (() -> Void)?

    private static let minWidth: CGFloat = 380
    private static let maxWidth: CGFloat = 800
    private static let windowHeight: CGFloat = 165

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
            contentRect: NSRect(x: 0, y: 0, width: savedWidth, height: Self.windowHeight),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        window.title = "Run"
        window.minSize = NSSize(width: Self.minWidth, height: Self.windowHeight)
        window.maxSize = NSSize(width: Self.maxWidth, height: Self.windowHeight)
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.isReleasedWhenClosed = false
        // participatesInCycle: visible in Mission Control, DockDoor, Cmd-Tab
        window.collectionBehavior = [.managed, .moveToActiveSpace, .participatesInCycle]
        window.center()

        super.init(window: window)

        window.delegate = self

        let proxy = RunViewProxy()
        self.runView = proxy

        let rootView = RunView(
            proxy: proxy,
            history: history,
            onRun: { [weak self] command, launchingNewAppInstance in
                self?.execute(command, launchingNewAppInstance: launchingNewAppInstance)
            },
            onCancel: { [weak self] in self?.close() },
            onBrowse: { [weak self] in self?.browse() }
        )

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.sizingOptions = []
        window.contentView = hostingView

        applyWindowStyle()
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

        if settings.vibrancyEnabled {
            window.backgroundColor = .clear
            window.isOpaque = false
        } else {
            window.backgroundColor = .windowBackgroundColor
            window.isOpaque = true
        }

    }

    required init?(coder: NSCoder) { nil }

    func focusInput() {
        runView?.triggerFocus()
    }

    func showAndFocus() {
        guard let window else { return }

        showWindow(nil)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        focusInput()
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
    @ObservationIgnored var visibleCommand: String = ""

    func triggerFocus() {
        DispatchQueue.main.async { self.focusTrigger += 1 }
    }

    func setCommand(_ value: String) {
        DispatchQueue.main.async { self.command = value }
    }

    func setPreviewCommand(_ value: String) {
        visibleCommand = value
    }
}
