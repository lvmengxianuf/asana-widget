import Foundation
import os

enum AppConfig {
    /// "TEAMID.asanawidget", filled in from Info.plist at build time.
    static let appGroupID: String =
        (Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String) ?? "asanawidget"
    static let urlScheme = "asanawidget"
    static let widgetKind = "AsanaTaskList"
    static let asanaDesktopBundleID = "com.electron.asana"
    static let refreshInterval: TimeInterval = 15 * 60
}

let log = Logger(subsystem: "asanawidget", category: "general")

/// URLs the widget opens; the menu bar app handles them.
enum Links {
    static func open(gid: String, permalink: String?) -> URL {
        var c = URLComponents()
        c.scheme = AppConfig.urlScheme
        c.host = "open"
        c.queryItems = [
            URLQueryItem(name: "task", value: gid),
            URLQueryItem(name: "url", value: permalink ?? "https://app.asana.com/0/0/\(gid)"),
        ]
        return c.url!
    }

    static func newTask(projectGID: String?, projectName: String?, workspaceGID: String?) -> URL {
        var c = URLComponents()
        c.scheme = AppConfig.urlScheme
        c.host = "new"
        var items: [URLQueryItem] = []
        if let workspaceGID { items.append(URLQueryItem(name: "workspace", value: workspaceGID)) }
        if let projectGID { items.append(URLQueryItem(name: "project", value: projectGID)) }
        if let projectName { items.append(URLQueryItem(name: "projectName", value: projectName)) }
        c.queryItems = items.isEmpty ? nil : items
        return c.url!
    }

    /// Clicking the widget outside a task or button: open this list in Asana.
    static func home(projectGID: String?, workspaceGID: String?) -> URL {
        var c = URLComponents()
        c.scheme = AppConfig.urlScheme
        c.host = "home"
        var items: [URLQueryItem] = []
        if let workspaceGID { items.append(URLQueryItem(name: "workspace", value: workspaceGID)) }
        if let projectGID { items.append(URLQueryItem(name: "project", value: projectGID)) }
        c.queryItems = items.isEmpty ? nil : items
        return c.url!
    }

    static let settings = URL(string: "\(AppConfig.urlScheme)://settings")!
}
