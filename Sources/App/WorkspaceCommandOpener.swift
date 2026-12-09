import AppKit
import RunCore

/// `CommandOpener` that opens things for real through `NSWorkspace`.
struct WorkspaceCommandOpener: CommandOpener {
    var workspace: NSWorkspace = .shared

    func perform(_ request: OpenRequest) {
        switch request {
        case .open(let url):
            workspace.open(url)
        case .openNewInstance(let appURL):
            workspace.openApplication(at: appURL, configuration: configuration(creatingNewInstance: true))
        case .openFile(let url, let appURL, let inNewInstance):
            workspace.open([url], withApplicationAt: appURL, configuration: configuration(creatingNewInstance: inNewInstance))
        }
    }

    private func configuration(creatingNewInstance: Bool) -> NSWorkspace.OpenConfiguration {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = creatingNewInstance
        return configuration
    }
}
