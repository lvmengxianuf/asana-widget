import AppIntents
import WidgetKit

// MARK: - Widget configuration ("Edit Widget")

enum ListModeOption: String, AppEnum {
    case myTasks, todayOverdue, thisWeek, project

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "List"
    static let caseDisplayRepresentations: [ListModeOption: DisplayRepresentation] = [
        .myTasks: "My Tasks",
        .todayOverdue: "Today & Overdue",
        .thisWeek: "Due This Week (incl. Overdue)",
        .project: "A Project",
    ]

    var kind: ListKind { ListKind(rawValue: rawValue) ?? .myTasks }
}

struct WorkspaceEntity: AppEntity {
    let id: String
    let name: String

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Workspace"
    static let defaultQuery = WorkspaceQuery()

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct WorkspaceQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [WorkspaceEntity] {
        let all = await allWorkspaces()
        return identifiers.compactMap { id in all.first { $0.id == id } }
    }

    func suggestedEntities() async throws -> [WorkspaceEntity] {
        await allWorkspaces()
    }

    private func allWorkspaces() async -> [WorkspaceEntity] {
        if let api = try? AsanaAPI.current(), let list = try? await api.me().workspaces, !list.isEmpty {
            SharedStore.workspaces = list
        }
        return SharedStore.workspaces.map { WorkspaceEntity(id: $0.gid, name: $0.name ?? $0.gid) }
    }
}

struct ProjectEntity: AppEntity {
    let id: String
    let name: String

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Asana Project"
    static let defaultQuery = ProjectQuery()

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct ProjectQuery: EntityStringQuery {
    /// Lets the project list follow the workspace picked in the same widget.
    @IntentParameterDependency<TaskListConfigIntent>(\.$workspace)
    var config

    func entities(for identifiers: [String]) async throws -> [ProjectEntity] {
        let api = try? AsanaAPI.current()
        var out: [ProjectEntity] = []
        for id in identifiers {
            if let api, let p = try? await api.project(id) {
                SharedStore.rememberProjects([p])
                out.append(ProjectEntity(id: p.gid, name: p.name))
            } else if let name = SharedStore.projectName(id) {
                out.append(ProjectEntity(id: id, name: name))
            }
        }
        return out
    }

    func entities(matching string: String) async throws -> [ProjectEntity] {
        try await search(string)
    }

    func suggestedEntities() async throws -> [ProjectEntity] {
        try await search("")
    }

    private func search(_ text: String) async throws -> [ProjectEntity] {
        let api = try AsanaAPI.current()
        // `config` is nil while the widget's workspace is unset; then use the default one.
        guard let ws = config?.workspace.id ?? SharedStore.workspaceGID else { throw AsanaError.noWorkspace }
        let projects = try await api.searchProjects(workspace: ws, query: text)
        SharedStore.rememberProjects(projects)
        return projects.map { ProjectEntity(id: $0.gid, name: $0.name) }
    }
}

struct TaskListConfigIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Asana Task List"
    static let description: IntentDescription? = IntentDescription("Choose which tasks this widget shows.")

    @Parameter(title: "Workspace", description: "Leave empty to use the default workspace from Settings.")
    var workspace: WorkspaceEntity?

    @Parameter(title: "Show", default: .myTasks)
    var mode: ListModeOption

    @Parameter(title: "Project")
    var project: ProjectEntity?

    static var parameterSummary: some ParameterSummary {
        When(\.$mode, .equalTo, .project) {
            Summary("\(\.$workspace): show \(\.$mode) \(\.$project)")
        } otherwise: {
            Summary("\(\.$workspace): show \(\.$mode)")
        }
    }
}

// MARK: - Checkbox action

struct CompleteTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Complete Asana Task"
    static let isDiscoverable = false

    @Parameter(title: "Task ID")
    var taskGID: String

    init() {}

    init(taskGID: String) {
        self.taskGID = taskGID
    }

    func perform() async throws -> some IntentResult {
        SharedStore.markCompleted(taskGID)
        do {
            try await AsanaAPI.current().complete(task: taskGID)
        } catch {
            SharedStore.unmarkCompleted(taskGID)
            log.error("complete failed: \(error.localizedDescription, privacy: .public)")
            throw error
        }
        return .result()
    }
}
