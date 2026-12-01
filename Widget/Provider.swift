import WidgetKit

struct TaskEntry: TimelineEntry {
    let date: Date
    let kind: ListKind
    let projectGID: String?
    /// Set only when the widget picks a workspace other than the default.
    var workspaceGID: String? = nil
    var workspaceName: String? = nil
    let snapshot: TaskListSnapshot?
    let errorMessage: String?

    static var sample: TaskEntry {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        func day(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: today)! }
        func row(_ id: String, _ name: String, _ due: Date?, notes: Bool = false, sub: Bool = false) -> TaskRow {
            TaskRow(gid: id, name: name, due: due, dueHasTime: false, hasNotes: notes, isSubtask: sub, permalink: nil)
        }
        let rows = [
            row("1", String(localized: "Write weekly report"), day(-1)),
            row("2", String(localized: "Prepare group meeting"), day(0), notes: true),
            row("3", String(localized: "Collect results"), nil, sub: true),
            row("4", String(localized: "Make slides"), nil, sub: true),
            row("5", String(localized: "Reply to collaborator"), day(2)),
            row("6", String(localized: "Submit travel reimbursement"), day(12)),
        ]
        return TaskEntry(
            date: Date(), kind: .myTasks, projectGID: nil,
            snapshot: TaskListSnapshot(title: ListKind.myTasks.title, rows: rows, fetchedAt: Date()),
            errorMessage: nil
        )
    }
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TaskEntry { .sample }

    func snapshot(for configuration: TaskListConfigIntent, in context: Context) async -> TaskEntry {
        if context.isPreview && TokenStore.load() == nil { return .sample }
        return await load(configuration)
    }

    func timeline(for configuration: TaskListConfigIntent, in context: Context) async -> Timeline<TaskEntry> {
        let entry = await load(configuration)
        return Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(AppConfig.refreshInterval)))
    }

    private func load(_ config: TaskListConfigIntent) async -> TaskEntry {
        let kind = config.mode.kind
        let projectGID = kind == .project ? config.project?.id : nil
        let workspaceGID = config.workspace?.id
        let workspaceName = config.workspace?.name
        let key = TaskListBuilder.cacheKey(kind: kind, projectGID: projectGID, workspaceGID: workspaceGID)
        do {
            let snap = try await TaskListBuilder.build(
                kind: kind, projectGID: projectGID, projectName: config.project?.name, workspaceGID: workspaceGID
            )
            SharedStore.saveSnapshot(snap, key: key)
            return TaskEntry(
                date: Date(), kind: kind, projectGID: projectGID,
                workspaceGID: workspaceGID, workspaceName: workspaceName,
                snapshot: snap, errorMessage: nil
            )
        } catch {
            log.error("widget load failed: \(error.localizedDescription, privacy: .public)")
            return TaskEntry(
                date: Date(), kind: kind, projectGID: projectGID,
                workspaceGID: workspaceGID, workspaceName: workspaceName,
                snapshot: SharedStore.loadSnapshot(key: key),
                errorMessage: error.localizedDescription
            )
        }
    }
}
