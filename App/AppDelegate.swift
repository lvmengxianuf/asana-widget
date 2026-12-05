import AppKit
import SwiftUI
import WidgetKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var quickAddPanel: QuickAddPanel?
    private let hotKey = HotKey()

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        hotKey.register { [weak self] in
            self?.showQuickAdd(projectGID: nil, projectName: nil)
        }
        log.info("app group: \(AppConfig.appGroupID, privacy: .public); keychain probe status: \(TokenStore.probeKeychain(), privacy: .public)")
        TokenStore.migrateFileToKeychainIfNeeded()
        WidgetCenter.shared.reloadAllTimelines()
        if TokenStore.load() == nil || SharedStore.workspaceGID == nil {
            showSettings()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        urls.forEach(handle)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return false
    }

    // MARK: - URL routes from the widget

    private func handle(_ url: URL) {
        guard url.scheme == AppConfig.urlScheme else { return }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let q = Dictionary(items.compactMap { i in i.value.map { (i.name, $0) } }, uniquingKeysWith: { a, _ in a })
        switch url.host {
        case "new":
            showQuickAdd(projectGID: q["project"], projectName: q["projectName"], workspaceGID: q["workspace"])
        case "open":
            if let s = q["url"], let web = URL(string: s) { TaskOpener.open(web) }
        case "home":
            Task { await TaskOpener.openList(projectGID: q["project"], workspaceGID: q["workspace"]) }
        case "settings":
            showSettings()
        default:
            break
        }
    }

    // MARK: - Menu bar

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: String(localized: "Asana Widget"))
        let menu = NSMenu()
        menu.addItem(menuItem(String(localized: "New Task"), #selector(newTask), key: "a", modifiers: [.control, .option]))
        menu.addItem(menuItem(String(localized: "Refresh Widgets"), #selector(reloadWidgets), key: "r"))
        menu.addItem(.separator())
        menu.addItem(menuItem(String(localized: "Settings…"), #selector(openSettings), key: ","))
        menu.addItem(menuItem(String(localized: "Quit"), #selector(quit), key: "q"))
        item.menu = menu
        statusItem = item
    }

    private func menuItem(_ title: String, _ action: Selector, key: String, modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.keyEquivalentModifierMask = modifiers
        i.target = self
        return i
    }

    @objc private func newTask() { showQuickAdd(projectGID: nil, projectName: nil) }
    @objc private func reloadWidgets() { WidgetCenter.shared.reloadAllTimelines() }
    @objc private func openSettings() { showSettings() }
    @objc private func quit() { NSApp.terminate(nil) }

    // MARK: - Windows

    func showSettings() {
        if settingsWindow == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
            w.title = String(localized: "Asana Widget Settings")
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
        }
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    func showQuickAdd(projectGID: String?, projectName: String?, workspaceGID: String? = nil) {
        quickAddPanel?.close()
        let panel = QuickAddPanel()
        let view = QuickAddView(
            presetProjectGID: projectGID, presetProjectName: projectName, presetWorkspaceGID: workspaceGID
        ) { [weak panel] in
            panel?.close()
        }
        panel.contentViewController = NSHostingController(rootView: view)

        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        if let vf = screen?.visibleFrame {
            let size = panel.frame.size
            panel.setFrameOrigin(NSPoint(x: vf.midX - size.width / 2, y: vf.minY + vf.height * 0.68 - size.height / 2))
        }
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
        quickAddPanel = panel
    }
}

final class QuickAddPanel: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 150),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        level = .floating
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
    }

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) { close() }
}
