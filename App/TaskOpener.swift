import AppKit

/// Opens a task in the Asana desktop app when it is installed, otherwise in the browser.
enum TaskOpener {
    static func open(_ web: URL) {
        if NSWorkspace.shared.urlForApplication(withBundleIdentifier: AppConfig.asanaDesktopBundleID) != nil {
            // Asana desktop routes asanadesktop:///app/<path> to https://app.asana.com/<path>.
            var s = "asanadesktop:///app" + web.path
            if let q = web.query { s += "?" + q }
            if let url = URL(string: s), NSWorkspace.shared.open(url) { return }
        }
        NSWorkspace.shared.open(web)
    }

    /// Opens "My Tasks" in a workspace, or a project when `projectGID` is set.
    /// Falls back to just bringing up Asana when the list can't be resolved (no token, offline).
    static func openList(projectGID: String?, workspaceGID: String?) async {
        if let projectGID {
            open(URL(string: "https://app.asana.com/0/\(projectGID)/list")!)
            return
        }
        if let ws = workspaceGID ?? SharedStore.workspaceGID {
            var gid = SharedStore.userTaskListGID(workspace: ws)
            if gid == nil, let list = try? await AsanaAPI.current().userTaskList(workspace: ws) {
                SharedStore.setUserTaskListGID(list.gid, workspace: ws)
                gid = list.gid
            }
            if let gid {
                open(URL(string: "https://app.asana.com/0/\(gid)/list")!)
                return
            }
        }
        if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: AppConfig.asanaDesktopBundleID) {
            _ = try? await NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
        } else {
            NSWorkspace.shared.open(URL(string: "https://app.asana.com/")!)
        }
    }
}
