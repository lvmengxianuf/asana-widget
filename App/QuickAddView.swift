import SwiftUI
import WidgetKit

struct QuickAddView: View {
    let presetProjectGID: String?
    let presetProjectName: String?
    let close: () -> Void

    private enum Due: Hashable { case none, today, tomorrow, pick }

    @State private var name = ""
    @State private var due: Due = .none
    @State private var pickedDate = Date()
    @State private var workspaceGID: String?
    @State private var workspaces: [AsanaRef] = SharedStore.workspaces
    @State private var projectGID: String?
    @State private var projects: [AsanaProject]
    @State private var busy = false
    @State private var error: String?
    @FocusState private var focused: Bool

    init(presetProjectGID: String?, presetProjectName: String?, presetWorkspaceGID: String?, close: @escaping () -> Void) {
        self.presetProjectGID = presetProjectGID
        self.presetProjectName = presetProjectName
        self.close = close
        _workspaceGID = State(initialValue: presetWorkspaceGID ?? SharedStore.workspaceGID)
        _projectGID = State(initialValue: presetProjectGID)
        if let gid = presetProjectGID {
            let name = presetProjectName ?? SharedStore.projectName(gid) ?? String(localized: "Current project")
            _projects = State(initialValue: [AsanaProject(gid: gid, name: name)])
        } else {
            _projects = State(initialValue: [])
        }
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("New task", text: $name)
                .textFieldStyle(.plain)
                .font(.system(size: 18))
                .focused($focused)
                .onSubmit(create)

            HStack(spacing: 10) {
                Picker("Due", selection: $due) {
                    Text("No date").tag(Due.none)
                    Text("Today").tag(Due.today)
                    Text("Tomorrow").tag(Due.tomorrow)
                    Text("Pick date").tag(Due.pick)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()

                if due == .pick {
                    DatePicker("", selection: $pickedDate, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.field)
                }
                Spacer()
            }

            HStack(spacing: 10) {
                if workspaces.count > 1 {
                    Picker("Workspace", selection: $workspaceGID) {
                        ForEach(workspaces, id: \.gid) { ws in
                            Text(verbatim: ws.name ?? ws.gid).tag(String?.some(ws.gid))
                        }
                    }
                    .frame(maxWidth: 210)
                }
                Picker("Add to", selection: $projectGID) {
                    Text("My Tasks").tag(String?.none)
                    ForEach(projects) { p in
                        Text(verbatim: p.name).tag(String?.some(p.gid))
                    }
                }
                .frame(maxWidth: 210)
                Spacer()
            }

            if let error {
                Text(verbatim: error)
                    .font(.callout)
                    .foregroundStyle(.red)
            }

            HStack {
                Text("Return to add · Esc to cancel")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Cancel", action: close)
                    .keyboardShortcut(.cancelAction)
                Button(busy ? String(localized: "Adding…") : String(localized: "Add"), action: create)
                    .keyboardShortcut(.defaultAction)
                    .disabled(trimmed.isEmpty || busy)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 26)
        .padding(.bottom, 14)
        .frame(width: 480)
        .onChange(of: workspaceGID) { _, _ in
            projectGID = nil
            projects = []
            Task { await loadProjects() }
        }
        .task { await setup() }
    }

    private func setup() async {
        focused = true
        guard let api = try? AsanaAPI.current() else {
            error = AsanaError.noToken.localizedDescription
            return
        }
        if workspaces.isEmpty, let list = try? await api.me().workspaces {
            SharedStore.workspaces = list
            workspaces = list
        }
        if workspaceGID == nil { workspaceGID = workspaces.first?.gid }
        await loadProjects()
    }

    private func loadProjects() async {
        guard let api = try? AsanaAPI.current(), let ws = workspaceGID else { return }
        guard let list = try? await api.searchProjects(workspace: ws, query: "") else { return }
        SharedStore.rememberProjects(list)
        var merged = projects
        for p in list where !merged.contains(where: { $0.gid == p.gid }) { merged.append(p) }
        projects = merged
    }

    private func create() {
        guard !trimmed.isEmpty, !busy else { return }
        busy = true
        error = nil
        let dueOn: String? = switch due {
        case .none: nil
        case .today: AsanaDate.dayString(Date())
        case .tomorrow: AsanaDate.dayString(Calendar.current.date(byAdding: .day, value: 1, to: Date())!)
        case .pick: AsanaDate.dayString(pickedDate)
        }
        let taskName = trimmed
        let project = projectGID
        let workspace = workspaceGID
        Task {
            do {
                let api = try AsanaAPI.current()
                guard let ws = workspace else { throw AsanaError.noWorkspace }
                try await api.createTask(name: taskName, workspace: ws, dueOn: dueOn, project: project)
                WidgetCenter.shared.reloadAllTimelines()
                close()
            } catch {
                self.error = error.localizedDescription
                busy = false
            }
        }
    }
}
