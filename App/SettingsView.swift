import ServiceManagement
import SwiftUI
import WidgetKit

struct SettingsView: View {
    @State private var tokenInput = ""
    @State private var hasToken = TokenStore.load() != nil
    @State private var userName: String? = SharedStore.userName
    @State private var workspaces: [AsanaRef] = []
    @State private var workspaceGID: String? = SharedStore.workspaceGID
    @State private var status: String?
    @State private var statusIsError = false
    @State private var busy = false
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section("Asana Account") {
                if hasToken {
                    LabeledContent("Signed in as", value: userName ?? "…")
                    if !workspaces.isEmpty {
                        Picker("Default workspace", selection: $workspaceGID) {
                            ForEach(workspaces, id: \.gid) { ws in
                                Text(verbatim: ws.name ?? ws.gid).tag(String?.some(ws.gid))
                            }
                        }
                        .onChange(of: workspaceGID) { _, new in
                            SharedStore.workspaceGID = new
                            WidgetCenter.shared.reloadAllTimelines()
                        }
                        Text("Used by the shortcut and by widgets without their own workspace. To pick one per widget: right-click the widget → Edit Widget.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Button("Sign Out", role: .destructive, action: logout)
                } else {
                    Text("In Asana: profile photo → Settings → Apps → Manage developer apps → Create new token. Copy it and paste it below.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Link("Open the Asana developer console", destination: URL(string: "https://app.asana.com/0/my-apps")!)
                    SecureField("Personal access token", text: $tokenInput)
                    Button(busy ? String(localized: "Verifying…") : String(localized: "Save & Verify")) {
                        Task { await saveToken() }
                    }
                    .disabled(tokenInput.isEmpty || busy)
                }
                if let status {
                    Text(verbatim: status)
                        .font(.callout)
                        .foregroundStyle(statusIsError ? Color.red : Color.secondary)
                }
            }

            Section("General") {
                Toggle("Launch at login (the shortcut only works while this app is running)", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in setLaunchAtLogin(on) }
                LabeledContent("New task shortcut", value: HotKey.displayString)
                Text("To add the widget: right-click the desktop → Edit Widgets → search for “Asana”. Right-click a widget → Edit Widget to choose what it shows.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .task { await refreshUser() }
    }

    private func saveToken() async {
        busy = true
        defer { busy = false }
        let token = tokenInput.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let me = try await AsanaAPI(token: token).me()
            let backend = try TokenStore.save(token)
            tokenInput = ""
            hasToken = true
            apply(me)
            status = String(localized: "Saved. The token is stored in: \(backend.label)")
            statusIsError = false
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            status = error.localizedDescription
            statusIsError = true
        }
    }

    private func apply(_ me: AsanaUser) {
        userName = me.name
        SharedStore.userName = me.name
        workspaces = me.workspaces ?? []
        SharedStore.workspaces = workspaces
        if workspaceGID == nil || !workspaces.contains(where: { $0.gid == workspaceGID }) {
            workspaceGID = workspaces.first?.gid
        }
        SharedStore.workspaceGID = workspaceGID
    }

    private func refreshUser() async {
        guard hasToken, let api = try? AsanaAPI.current() else { return }
        do {
            apply(try await api.me())
        } catch {
            status = error.localizedDescription
            statusIsError = true
        }
    }

    private func logout() {
        TokenStore.delete()
        hasToken = false
        userName = nil
        workspaces = []
        SharedStore.userName = nil
        status = nil
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            status = String(localized: "Couldn't change launch at login: \(error.localizedDescription)")
            statusIsError = true
        }
    }
}
