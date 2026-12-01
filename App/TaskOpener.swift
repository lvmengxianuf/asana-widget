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
}
