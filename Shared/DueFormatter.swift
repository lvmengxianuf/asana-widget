import Foundation

/// Dida-style due labels in the system language: Today / Yesterday / Thu / Nov 22 / 1/1/27.
enum DueFormatter {
    static func label(for date: Date, hasTime: Bool, now: Date = Date()) -> String {
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date)).day ?? 0

        var text: String
        switch days {
        case -1...1:
            text = relative.string(from: date)
        case 2...6:
            text = format("EEE", date)
        default:
            let sameYear = cal.component(.year, from: date) == cal.component(.year, from: now)
            text = format(sameYear ? "MMMd" : "yyMd", date)
        }
        if hasTime { text += " " + time.string(from: date) }
        return text
    }

    private static let relative: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        f.doesRelativeDateFormatting = true
        return f
    }()

    private static let time: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .none
        f.timeStyle = .short
        return f
    }()

    private static func format(_ template: String, _ date: Date) -> String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: date)
    }
}
