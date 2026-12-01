import Foundation

struct AsanaRef: Codable, Hashable, Sendable {
    let gid: String
    let name: String?
}

struct AsanaUser: Codable, Sendable {
    let gid: String
    let name: String
    let workspaces: [AsanaRef]?
}

struct AsanaProject: Codable, Hashable, Sendable, Identifiable {
    let gid: String
    let name: String
    var id: String { gid }
}

struct AsanaTask: Codable, Hashable, Sendable {
    let gid: String
    let name: String
    let dueOn: String?
    let dueAt: String?
    let notes: String?
    let numSubtasks: Int?
    let parent: AsanaRef?
    let permalinkURL: String?
    let completed: Bool?

    enum CodingKeys: String, CodingKey {
        case gid, name, notes, parent, completed
        case dueOn = "due_on"
        case dueAt = "due_at"
        case numSubtasks = "num_subtasks"
        case permalinkURL = "permalink_url"
    }

    var hasNotes: Bool {
        !(notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var dueDate: Date? {
        if let dueAt, let d = AsanaDate.parseDateTime(dueAt) { return d }
        if let dueOn { return AsanaDate.parseDay(dueOn) }
        return nil
    }
}

enum AsanaDate {
    static func parseDateTime(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }

    /// "2026-12-01" -> local midnight of that day.
    static func parseDay(_ s: String) -> Date? {
        let parts = s.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    static func dayString(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

enum ListKind: String, Codable, Sendable {
    case myTasks, todayOverdue, thisWeek, project

    var title: String {
        switch self {
        case .myTasks: String(localized: "My Tasks")
        case .todayOverdue: String(localized: "Today")
        case .thisWeek: String(localized: "This Week")
        case .project: String(localized: "Project")
        }
    }
}

/// One line in the widget.
struct TaskRow: Codable, Hashable, Identifiable, Sendable {
    let gid: String
    let name: String
    let due: Date?
    let dueHasTime: Bool
    let hasNotes: Bool
    let isSubtask: Bool
    let permalink: String?
    var id: String { gid }

    func isOverdue(now: Date = Date()) -> Bool {
        guard let due else { return false }
        return dueHasTime ? due < now : due < Calendar.current.startOfDay(for: now)
    }
}

struct TaskListSnapshot: Codable, Sendable {
    let title: String
    let rows: [TaskRow]
    let fetchedAt: Date
}
