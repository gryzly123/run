import AppKit

/// Fills the whole window, title bar included, and shows its content either plainly or on a glass backdrop.
final class WindowBackdropView: NSView {
    private let content: NSView
    private var backdrop: NSView?

    var isGlass = false {
        didSet {
            guard isGlass != oldValue else { return }
            rebuildHierarchy()
        }
    }

    init(content: NSView) {
        self.content = content
        super.init(frame: content.frame)
        autoresizingMask = [.width, .height]
        rebuildHierarchy()
    }

    required init?(coder: NSCoder) { nil }

    private func rebuildHierarchy() {
        content.removeFromSuperview()
        backdrop?.removeFromSuperview()
        backdrop = nil

        guard isGlass else {
            fill(self, with: content)
            return
        }

        let newBackdrop = makeBackdrop()
        fill(self, with: newBackdrop)
        backdrop = newBackdrop
    }

    private func makeBackdrop() -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = .regular
            glass.cornerRadius = 0
            glass.contentView = content
            pinEdges(of: content, to: glass)
            return glass
        }
        let blur = NSVisualEffectView()
        blur.material = .underWindowBackground
        blur.blendingMode = .behindWindow
        blur.state = .active
        fill(blur, with: content)
        return blur
    }

    private func fill(_ container: NSView, with subview: NSView) {
        subview.translatesAutoresizingMaskIntoConstraints = true
        subview.frame = container.bounds
        subview.autoresizingMask = [.width, .height]
        container.addSubview(subview)
    }

    private func pinEdges(of subview: NSView, to container: NSView) {
        subview.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            subview.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            subview.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            subview.topAnchor.constraint(equalTo: container.topAnchor),
            subview.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
    }
}
