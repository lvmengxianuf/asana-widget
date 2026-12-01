import Foundation

/// Fetches tasks for one widget configuration and flattens them into rows:
/// top-level tasks sorted by due date, each followed by its open subtasks (indented).
enum TaskListBuilder {
    static let maxParentsToExpand = 15

    static func cacheKey(kind: ListKind, projectGID: String?, workspaceGID: String?) -> String {
        kind == .project ? "project-\(projectGID ?? "none")" : "\(kind.rawValue)-\(workspaceGID ?? "default")"
    }

    /// `workspaceGID` nil means the default workspace from Settings.
    static func build(kind: ListKind, projectGID: String?, projectName: String?, workspaceGID: String?) async throws -> TaskListSnapshot {
        let api = try AsanaAPI.current()
        guard let workspace = workspaceGID ?? SharedStore.workspaceGID else { throw AsanaError.noWorkspace }

        var tasks: [AsanaTask]
        var title = kind.title
        if kind == .project {
            guard let projectGID else { throw AsanaError.noProject }
            tasks = try await api.projectTasks(project: projectGID)
            if let projectName {
                title = projectName
            } else if let p = try? await api.project(projectGID) {
                title = p.name
            }
        } else {
            tasks = try await api.myTasks(workspace: workspace)
        }

        let done = SharedStore.recentlyCompleted()
        tasks.removeAll { done.contains($0.gid) || $0.completed == true }

        let cal = Calendar.current
        let startOfToday = cal.startOfDay(for: Date())
        let endOfToday = cal.date(byAdding: .day, value: 1, to: startOfToday)!
        let endOfWeek = cal.date(byAdding: .day, value: 7, to: startOfToday)!
        switch kind {
        case .todayOverdue:
            tasks = tasks.filter { t in t.dueDate.map { $0 < endOfToday } ?? false }
        case .thisWeek:
            tasks = tasks.filter { t in t.dueDate.map { $0 < endOfWeek } ?? false }
        case .myTasks, .project:
            break
        }

        // Split into top-level tasks and subtasks whose parent is also in the list.
        let listed = Set(tasks.map(\.gid))
        var nested: [String: [AsanaTask]] = [:]
        var top: [AsanaTask] = []
        for t in tasks {
            if let p = t.parent?.gid, listed.contains(p) {
                nested[p, default: []].append(t)
            } else {
                top.append(t)
            }
        }
        top = sortedByDue(top)

        // Fetch open subtasks for the first parents that have any.
        let parents = Array(top.filter { ($0.numSubtasks ?? 0) > 0 }.prefix(maxParentsToExpand).map(\.gid))
        let fetched: [String: [AsanaTask]] = await withTaskGroup(of: (String, [AsanaTask]).self) { group in
            for gid in parents {
                group.addTask { (gid, (try? await api.subtasks(of: gid)) ?? []) }
            }
            var out: [String: [AsanaTask]] = [:]
            for await (gid, subs) in group { out[gid] = subs }
            return out
        }

        var rows: [TaskRow] = []
        var seen = Set<String>()
        for t in top {
            guard seen.insert(t.gid).inserted else { continue }
            rows.append(row(t, isSubtask: false))
            var children = fetched[t.gid] ?? []
            for extra in nested[t.gid] ?? [] where !children.contains(where: { $0.gid == extra.gid }) {
                children.append(extra)
            }
            for c in children where !done.contains(c.gid) && c.completed != true {
                guard seen.insert(c.gid).inserted else { continue }
                rows.append(row(c, isSubtask: true))
            }
        }
        return TaskListSnapshot(title: title, rows: rows, fetchedAt: Date())
    }

    /// Earliest due first, undated last; ties keep Asana's order.
    private static func sortedByDue(_ items: [AsanaTask]) -> [AsanaTask] {
        items.enumerated()
            .map { (offset: $0.offset, task: $0.element, due: $0.element.dueDate) }
            .sorted { a, b in
                switch (a.due, b.due) {
                case let (x?, y?): return x != y ? x < y : a.offset < b.offset
                case (.some, .none): return true
                case (.none, .some): return false
                case (.none, .none): return a.offset < b.offset
                }
            }
            .map(\.task)
    }

    private static func row(_ t: AsanaTask, isSubtask: Bool) -> TaskRow {
        TaskRow(
            gid: t.gid, name: t.name, due: t.dueDate, dueHasTime: t.dueAt != nil,
            hasNotes: t.hasNotes, isSubtask: isSubtask, permalink: t.permalinkURL
        )
    }
}
