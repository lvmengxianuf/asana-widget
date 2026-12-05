import Foundation

enum AsanaError: LocalizedError {
    case noToken, unauthorized, noWorkspace, noProject, badResponse
    case server(Int, String)

    var errorDescription: String? {
        switch self {
        case .noToken:
            String(localized: "Not signed in: click the menu bar icon → Settings and paste your Asana token.")
        case .unauthorized:
            String(localized: "The token is invalid or expired. Enter it again in Settings.")
        case .noWorkspace:
            String(localized: "No workspace selected: click the menu bar icon → Settings.")
        case .noProject:
            String(localized: "No project selected: right-click the widget → Edit Widget.")
        case .badResponse:
            String(localized: "Couldn't read Asana's response.")
        case .server(let code, let msg):
            msg.isEmpty
                ? String(localized: "Asana error \(code)")
                : String(localized: "Asana error \(code): \(msg)")
        }
    }
}

private struct Envelope<T: Decodable>: Decodable {
    let data: T
    let next_page: NextPage?
    struct NextPage: Decodable { let offset: String? }
}

private struct ErrorEnvelope: Decodable {
    let errors: [Item]
    struct Item: Decodable { let message: String? }
}

struct AsanaAPI: Sendable {
    let token: String

    private static let base = "https://app.asana.com/api/1.0"
    static let taskFields = "name,due_on,due_at,notes,num_subtasks,parent.name,permalink_url,completed"

    static func current() throws -> AsanaAPI {
        guard let t = TokenStore.load(), !t.isEmpty else { throw AsanaError.noToken }
        return AsanaAPI(token: t)
    }

    // MARK: - Transport

    private func send<T: Decodable>(
        _ path: String,
        method: String = "GET",
        query: [String: String] = [:],
        body: [String: Any]? = nil
    ) async throws -> Envelope<T> {
        var comps = URLComponents(string: Self.base + path)!
        if !query.isEmpty {
            comps.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        var req = URLRequest(url: comps.url!)
        req.httpMethod = method
        req.timeoutInterval = 20
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            req.httpBody = try JSONSerialization.data(withJSONObject: ["data": body])
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if code == 401 { throw AsanaError.unauthorized }
        guard (200..<300).contains(code) else {
            let msg = (try? JSONDecoder().decode(ErrorEnvelope.self, from: data))?.errors.first?.message ?? ""
            log.error("Asana \(method, privacy: .public) \(path, privacy: .public) -> \(code)")
            throw AsanaError.server(code, msg)
        }
        do {
            return try JSONDecoder().decode(Envelope<T>.self, from: data)
        } catch {
            log.error("decode failed for \(path, privacy: .public): \(String(describing: error), privacy: .public)")
            throw AsanaError.badResponse
        }
    }

    private func all<T: Decodable>(_ path: String, query: [String: String], maxPages: Int = 5) async throws -> [T] {
        var q = query
        q["limit"] = "100"
        var out: [T] = []
        for _ in 0..<maxPages {
            let env: Envelope<[T]> = try await send(path, query: q)
            out += env.data
            guard let offset = env.next_page?.offset else { break }
            q["offset"] = offset
        }
        return out
    }

    // MARK: - Endpoints

    func me() async throws -> AsanaUser {
        let env: Envelope<AsanaUser> = try await send("/users/me", query: ["opt_fields": "name,workspaces.name"])
        return env.data
    }

    /// Incomplete tasks assigned to me (includes subtasks assigned to me).
    func myTasks(workspace: String) async throws -> [AsanaTask] {
        try await all("/tasks", query: [
            "assignee": "me", "workspace": workspace,
            "completed_since": "now", "opt_fields": Self.taskFields,
        ])
    }

    /// Incomplete top-level tasks in a project.
    func projectTasks(project: String) async throws -> [AsanaTask] {
        try await all("/projects/\(project)/tasks", query: [
            "completed_since": "now", "opt_fields": Self.taskFields,
        ])
    }

    func subtasks(of gid: String) async throws -> [AsanaTask] {
        let list: [AsanaTask] = try await all("/tasks/\(gid)/subtasks", query: ["opt_fields": Self.taskFields], maxPages: 1)
        return list.filter { $0.completed != true }
    }

    /// The "My Tasks" list of the current user in a workspace.
    func userTaskList(workspace: String) async throws -> AsanaRef {
        let env: Envelope<AsanaRef> = try await send("/users/me/user_task_list", query: ["workspace": workspace, "opt_fields": "name"])
        return env.data
    }

    func project(_ gid: String) async throws -> AsanaProject {
        let env: Envelope<AsanaProject> = try await send("/projects/\(gid)", query: ["opt_fields": "name"])
        return env.data
    }

    /// Empty query returns recently used projects.
    func searchProjects(workspace: String, query: String) async throws -> [AsanaProject] {
        let env: Envelope<[AsanaProject]> = try await send("/workspaces/\(workspace)/typeahead", query: [
            "resource_type": "project", "query": query, "count": "30", "opt_fields": "name",
        ])
        return env.data
    }

    func complete(task gid: String) async throws {
        let _: Envelope<AsanaRef> = try await send("/tasks/\(gid)", method: "PUT", query: ["opt_fields": "name"], body: ["completed": true])
    }

    @discardableResult
    func createTask(name: String, workspace: String, dueOn: String?, project: String?) async throws -> AsanaTask {
        var body: [String: Any] = ["name": name, "assignee": "me"]
        if let project {
            body["projects"] = [project]
        } else {
            body["workspace"] = workspace
        }
        if let dueOn { body["due_on"] = dueOn }
        let env: Envelope<AsanaTask> = try await send("/tasks", method: "POST", query: ["opt_fields": Self.taskFields], body: body)
        return env.data
    }
}
