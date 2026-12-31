import Foundation
struct Snapshot: Codable {
    var count: Int
    var date: String
    var zone: String
    var done: Bool
    static let store = UserDefaults(suiteName: "group.app.daykit.mobile")
    static func read() -> Snapshot? {
        guard let data = store?.data(forKey:"daily") else { return nil }
        return try? JSONDecoder().decode(Self.self, from:data)
    }
    var isToday: Bool {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = TimeZone(identifier:zone)
        f.dateFormat = "yyyy-MM-dd"
        return date == f.string(from:Date())
    }
    var label: String {
        isToday ? "🔥 \(count) дн. · " + (done ? "Готово ✓" : "К публикации") : "Обновить серию"
    }
}
