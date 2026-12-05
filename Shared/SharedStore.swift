import Foundation

/// Settings and caches shared between the app and the widget through the app group.
enum SharedStore {
    static var defaults: UserDefaults {
        UserDefaults(suiteName: AppConfig.appGroupID) ?? .standard
    }

    static var containerURL: URL? {
        guard let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppConfig.appGroupID) else {
            return nil
        }
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static var workspaceGID: String? {
        get { defaults.string(forKey: "workspaceGID") }
        set { defaults.set(newValue, forKey: "workspaceGID") }
    }

    static var userName: String? {
        get { defaults.string(forKey: "userName") }
        set { defaults.set(newValue, forKey: "userName") }
    }

    /// All workspaces the user belongs to, cached for offline config and the quick-add panel.
    static var workspaces: [AsanaRef] {
        get {
            guard let data = defaults.data(forKey: "workspaces") else { return [] }
            return (try? JSONDecoder().decode([AsanaRef].self, from: data)) ?? []
        }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "workspaces") }
    }

    static func workspaceName(_ gid: String) -> String? {
        workspaces.first { $0.gid == gid }?.name
    }

    /// gid of "My Tasks" per workspace; it never changes, so it is fetched once.
    static func userTaskListGID(workspace: String) -> String? {
        defaults.string(forKey: "userTaskList-\(workspace)")
    }

    static func setUserTaskListGID(_ gid: String, workspace: String) {
        defaults.set(gid, forKey: "userTaskList-\(workspace)")
    }

    // MARK: - Project names (so the widget config still shows names offline)

    static func rememberProjects(_ projects: [AsanaProject]) {
        var map = defaults.dictionary(forKey: "projectNames") as? [String: String] ?? [:]
        for p in projects { map[p.gid] = p.name }
        defaults.set(map, forKey: "projectNames")
    }

    static func projectName(_ gid: String) -> String? {
        (defaults.dictionary(forKey: "projectNames") as? [String: String])?[gid]
    }

    // MARK: - Recently completed tasks
    // Hidden for 10 minutes so a stale API read can't bring a just-checked task back.

    private static let completedKey = "recentlyCompleted"

    private static func completedMap() -> [String: Double] {
        defaults.dictionary(forKey: completedKey) as? [String: Double] ?? [:]
    }

    static func markCompleted(_ gid: String) {
        var map = completedMap()
        map[gid] = Date().timeIntervalSince1970
        defaults.set(map, forKey: completedKey)
    }

    static func unmarkCompleted(_ gid: String) {
        var map = completedMap()
        map[gid] = nil
        defaults.set(map, forKey: completedKey)
    }

    static func recentlyCompleted() -> Set<String> {
        let cutoff = Date().timeIntervalSince1970 - 600
        let map = completedMap().filter { $0.value > cutoff }
        defaults.set(map, forKey: completedKey)
        return Set(map.keys)
    }

    // MARK: - Snapshot cache (shown when offline)

    private static func cacheURL(_ key: String) -> URL? {
        containerURL?.appendingPathComponent("cache-\(key).json")
    }

    static func saveSnapshot(_ snapshot: TaskListSnapshot, key: String) {
        guard let url = cacheURL(key), let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func loadSnapshot(key: String) -> TaskListSnapshot? {
        guard let url = cacheURL(key),
              let data = try? Data(contentsOf: url),
              let snap = try? JSONDecoder().decode(TaskListSnapshot.self, from: data) else { return nil }
        let done = recentlyCompleted()
        return TaskListSnapshot(title: snap.title, rows: snap.rows.filter { !done.contains($0.gid) }, fetchedAt: snap.fetchedAt)
    }
}
