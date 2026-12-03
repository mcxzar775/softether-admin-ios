import Foundation

enum Formatters {
    static func bytes(_ value: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(clamping: value), countStyle: .binary)
    }

    static func number(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func date(_ value: Date?) -> String {
        guard let value else { return "—" }
        if value.timeIntervalSince1970 < 1 { return "—" }
        return dateTime.string(from: value)
    }

    static func relative(_ value: Date?) -> String {
        guard let value else { return "—" }
        if value.timeIntervalSince1970 < 1 { return "—" }
        return relativeDate.string(for: value) ?? date(value)
    }

    static func duration(from start: Date?) -> String {
        guard let start, start.timeIntervalSince1970 > 1 else { return "—" }
        let seconds = max(0, Int(Date().timeIntervalSince(start)))
        let days = seconds / 86400
        let hours = (seconds % 86400) / 3600
        let minutes = (seconds % 3600) / 60
        if days > 0 { return "\(days) 天 \(hours) 小时" }
        if hours > 0 { return "\(hours) 小时 \(minutes) 分" }
        return "\(minutes) 分钟"
    }

    private static let dateTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    private static let relativeDate: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.unitsStyle = .short
        return formatter
    }()
}
