import Foundation

struct EventItem: Codable {
    let title: String?
    let link: String?
    let startDateTime: String?
    let endDateTime: String?
    let location: String?
    let isActive: Bool?
    let image: String?
    let phrases: [String]?
}

extension EventItem {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return calendar
    }()

    // 管理画面は日付だけを "2026-10-20T00:00:00Z" の形で保存する。末尾はZだが中身は日本の日付なので、東京時間として読む
    private static let parser: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
        return f
    }()

    var startDate: Date? { startDateTime.flatMap(Self.parser.date(from:)) }
    var endDate: Date? { endDateTime.flatMap(Self.parser.date(from:)) }
    func hasStarted(on date: Date) -> Bool {
        startDate.map { date >= $0 } ?? true
    }

    func daysUntilEnd(on date: Date) -> Int? {
        guard let endDate else { return nil }
        let calendar = Self.calendar
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                       to: calendar.startOfDay(for: endDate)).day
    }

    func isEndingSoon(on date: Date) -> Bool {
        guard hasStarted(on: date), let days = daysUntilEnd(on: date) else { return false }
        return (0...7).contains(days)
    }
}

struct NoticeItem: Codable {
    let message: String
    let isActive: Bool
    let startDateTime: String?
    let endDateTime: String?
}
