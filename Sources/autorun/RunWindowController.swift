import AppKit
import SwiftUI

final class RunWindowController: NSWindowController {
    private let history = HistoryStore.shared
    private var runView: RunViewProxy?

    private static let defaultWidth: CGFloat = 420
    private static let windowHeight: CGFloat = 165

    static func makeAndShow() -> RunWindowController {
        let controller = RunWindowController()
        if AppSettings.shared.prefillLastCommand, let last = HistoryStore.shared.entries.first {
            controller.runView?.command = last
        }
        NSApp.activate(ignoringOtherApps: true)
        controller.showWindow(nil)
        controller.window?.makeKeyAndOrderFront(nil)
        controller.focusInput()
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
        window.minSize = NSSize(width: Self.defaultWidth, height: Self.windowHeight)
        window.maxSize = NSSize(width: 800, height: Self.windowHeight)
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.isReleasedWhenClosed = false
        // participatesInCycle: visible in Mission Control, DockDoor, Cmd-Tab
        window.collectionBehavior = [.managed, .participatesInCycle]
        window.center()

        super.init(window: window)

        window.delegate = self

        let proxy = RunViewProxy()
        self.runView = proxy

        let rootView = RunViewContainer(
            proxy: proxy,
            history: history,
            onRun: { [weak self] command in self?.execute(command) },
            onCancel: { [weak self] in self?.close() },
            onBrowse: { [weak self] in self?.browse() }
        )

        // The container is the actual contentView — its size is locked to the window frame.
        // NSHostingView is constrained to fill the container so SwiftUI never drives window size.
        let container = NSView()
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.sizingOptions = []
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(hostingView)
        NSLayoutConstraint.activate([
            hostingView.topAnchor.constraint(equalTo: container.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            hostingView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: container.trailingAnchor)
        ])
        window.contentView = container

        applyWindowStyle()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applyWindowStyle),
            name: AppSettings.appearanceSettingsChanged,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func applyWindowStyle() {
        guard let window else { return }
        let settings = AppSettings.shared
        window.appearance = settings.appearanceMode.nsAppearance

        if settings.opaqueWindowEnabled {
            window.backgroundColor = .clear
            window.isOpaque = false
        } else {
            window.backgroundColor = .windowBackgroundColor
        }

    }

    required init?(coder: NSCoder) { nil }

    func focusInput() {
        runView?.triggerFocus()
    }

    private func execute(_ command: String) {
        history.add(command)
        do {
            try CommandDispatcher.run(command)
            close()
        } catch {
            presentError(error)
        }
    }

    private func browse() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.beginSheetModal(for: window!) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.runView?.setCommand(url.path)
        }
    }
}

extension RunWindowController: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        if let width = window?.frame.size.width {
            AppSettings.shared.runWindowWidth = width
        }
    }
}

final class RunViewProxy: ObservableObject {
    @Published var focusTrigger: Int = 0
    @Published var command: String = ""

    func triggerFocus() {
        DispatchQueue.main.async { self.focusTrigger += 1 }
    }

    func setCommand(_ value: String) {
        DispatchQueue.main.async { self.command = value }
    }
}

private struct RunViewContainer: View {
    @ObservedObject var proxy: RunViewProxy
    let history: HistoryStore
    var onRun: (String) -> Void
    var onCancel: () -> Void
    var onBrowse: () -> Void

    var body: some View {
        RunView(
            command: $proxy.command,
            history: history,
            onRun: onRun,
            onCancel: onCancel,
            onBrowse: onBrowse,
            focusTrigger: proxy.focusTrigger
        )
    }
}
