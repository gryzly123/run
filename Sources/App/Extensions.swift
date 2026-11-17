import AppKit

extension NSAppearance {
    func resolvedCGColor(_ color: NSColor) -> CGColor {
        var resolvedColor = color.cgColor
        performAsCurrentDrawingAppearance {
            resolvedColor = color.cgColor
        }
        return resolvedColor
    }
}

extension NSApplication {
    /// Quits the app and opens it again once this process is gone, so that the new instance can take over the global hot key.
    func relaunch() {
        let waitForExitThenOpen = Process()
        waitForExitThenOpen.executableURL = URL(fileURLWithPath: "/bin/sh")
        waitForExitThenOpen.arguments = [
            "-c",
            #"while kill -0 "$0" 2>/dev/null; do sleep 0.1; done; open "$1""#,
            String(ProcessInfo.processInfo.processIdentifier),
            Bundle.main.bundlePath,
        ]
        do {
            try waitForExitThenOpen.run()
            terminate(nil)
        } catch {
            presentError(error)
        }
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
