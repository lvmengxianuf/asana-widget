import AppIntents
import SwiftUI
import WidgetKit

@main
struct AsanaWidgetBundle: WidgetBundle {
    var body: some Widget {
        TaskListWidget()
    }
}

struct TaskListWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: AppConfig.widgetKind, intent: TaskListConfigIntent.self, provider: Provider()) { entry in
            TaskListWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Asana Tasks")
        .description("Shows your Asana tasks. Check them off right here, or click + to add one.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge, .systemExtraLargePortrait])
    }
}

// MARK: - Layout

struct TaskListWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TaskEntry

    private let rowHeight: CGFloat = 22
    private let headerHeight: CGFloat = 26

    private var rows: [TaskRow] { entry.snapshot?.rows ?? [] }
    private var title: String { entry.snapshot?.title ?? entry.kind.title }
    private var compact: Bool { family == .systemSmall }
    private var columns: Int { family == .systemExtraLarge ? 2 : 1 }

    var body: some View {
        GeometryReader { geo in
            VStack(alignment: .leading, spacing: 2) {
                header
                    .frame(height: headerHeight)
                content(height: geo.size.height - headerHeight - 2)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        // Clicks outside a task, checkbox or + open this list in Asana.
        .widgetURL(Links.home(projectGID: entry.kind == .project ? entry.projectGID : nil, workspaceGID: entry.workspaceGID))
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(verbatim: title)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
            if entry.snapshot != nil {
                Text(verbatim: "\(rows.count)")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            if let ws = entry.workspaceName, entry.kind != .project, !compact {
                Text(verbatim: ws)
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
            if entry.errorMessage != nil && entry.snapshot != nil {
                // Showing cached data because the last refresh failed.
                Image(systemName: "exclamationmark.icloud")
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
            }
            Spacer(minLength: 4)
            Link(destination: Links.newTask(
                projectGID: entry.kind == .project ? entry.projectGID : nil,
                projectName: entry.kind == .project ? entry.snapshot?.title : nil,
                workspaceGID: entry.workspaceGID
            )) {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .regular))
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
        }
    }

    @ViewBuilder
    private func content(height: CGFloat) -> some View {
        if entry.snapshot == nil, let message = entry.errorMessage {
            Link(destination: Links.settings) {
                Text(verbatim: message)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        } else if rows.isEmpty {
            Text("No open tasks")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.top, 4)
        } else {
            let perColumn = max(1, Int(height / rowHeight))
            let capacity = perColumn * columns
            let overflow = rows.count > capacity
            let shownCount = overflow ? capacity - 1 : rows.count
            let shown = Array(rows.prefix(shownCount))
            let more = rows.count - shownCount
            if columns == 2 {
                HStack(alignment: .top, spacing: 18) {
                    column(Array(shown.prefix(perColumn)), more: 0)
                    column(Array(shown.dropFirst(perColumn)), more: more)
                }
            } else {
                column(shown, more: more)
            }
        }
    }

    private func column(_ items: [TaskRow], more: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items) { row in
                TaskRowView(row: row, compact: compact, now: entry.date)
                    .frame(height: rowHeight)
            }
            if more > 0 {
                Text("\(more) more")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .frame(height: rowHeight)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

// MARK: - Row

struct TaskRowView: View {
    let row: TaskRow
    let compact: Bool
    let now: Date

    var body: some View {
        HStack(spacing: 8) {
            Toggle(isOn: false, intent: CompleteTaskIntent(taskGID: row.gid)) {
                EmptyView()
            }
            .toggleStyle(CheckboxToggleStyle())

            Link(destination: Links.open(gid: row.gid, permalink: row.permalink)) {
                HStack(spacing: 4) {
                    Text(verbatim: row.name)
                        .font(.system(size: 12.5))
                        .foregroundStyle(compact && row.isOverdue(now: now) ? Color.red : Color.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if row.hasNotes && !compact {
                        Image(systemName: "text.alignleft")
                            .font(.system(size: 8.5))
                            .foregroundStyle(.tertiary)
                    }
                    Spacer(minLength: 4)
                    if !compact, let due = row.due {
                        Text(verbatim: DueFormatter.label(for: due, hasTime: row.dueHasTime, now: now))
                            .font(.system(size: 11))
                            .foregroundStyle(row.isOverdue(now: now) ? Color.red : Color.secondary)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                .contentShape(Rectangle())
            }
        }
        .padding(.leading, row.isSubtask ? 20 : 0)
    }
}

struct CheckboxToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        ZStack {
            if configuration.isOn {
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .fill(Color.accentColor)
                Image(systemName: "checkmark")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(.white)
            } else {
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .strokeBorder(Color.secondary, lineWidth: 1.2)
            }
        }
        .frame(width: 14, height: 14)
        .contentShape(Rectangle())
    }
}
