import Foundation

// Compiled into both the app and the widget extension.

struct WidgetTx: Codable, Hashable {
    var title: String
    var amount: Double
    var income: Bool
    var date: Date
    var symbol: String
    var colorHex: String
}

struct WidgetSnapshot: Codable {
    var generatedAt: Date
    var arabic: Bool
    var currency: String
    var hideAmounts: Bool
    var allowanceToday: Double
    var spentToday: Double
    var leftToday: Double
    var allowanceTomorrow: Double
    var budget: Double
    var spent: Double
    var remaining: Double
    var daysLeft: Int
    var dayIndex: Int
    var daysTotal: Int
    var daysToPayday: Int
    var nextBillName: String?
    var nextBillAmount: Double?
    var nextBillDate: Date?
    var recent: [WidgetTx]

    static let sample = WidgetSnapshot(
        generatedAt: Date(), arabic: true, currency: "ر.س", hideAmounts: false,
        allowanceToday: 145, spentToday: 38, leftToday: 107, allowanceTomorrow: 140,
        budget: 3000, spent: 1680, remaining: 1320, daysLeft: 9, dayIndex: 22, daysTotal: 30, daysToPayday: 8,
        nextBillName: "STC", nextBillAmount: 230, nextBillDate: Date().addingTimeInterval(86400 * 2),
        recent: [WidgetTx(title: "Starbucks", amount: 23, income: false, date: Date(), symbol: "cup.and.saucer.fill", colorHex: "#A16207")])
}

/// Finds the app group even after SideStore renames it (group.<bundle id>.<team id>).
enum AppGroup {
    static let base = "group.com.almalki.rased"

    static let identifier: String? = {
        var candidates: [String] = []
        if let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
           let data = try? Data(contentsOf: url),
           let groups = groupsInProfile(data) {
            candidates.append(contentsOf: groups)
        }
        candidates.append(base)
        for id in candidates where FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) != nil {
            return id
        }
        return nil
    }()

    static var containerURL: URL? {
        guard let id = identifier else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    }

    static func groupsInProfile(_ data: Data) -> [String]? {
        guard let text = String(data: data, encoding: .isoLatin1),
              let start = text.range(of: "<?xml"),
              let end = text.range(of: "</plist>"),
              start.lowerBound < end.upperBound else { return nil }
        let xml = String(text[start.lowerBound..<end.upperBound])
        guard let xmlData = xml.data(using: .isoLatin1),
              let plist = try? PropertyListSerialization.propertyList(from: xmlData, format: nil) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String] else { return nil }
        return groups.sorted { a, b in a.lowercased().contains("rased") && !b.lowercased().contains("rased") }
    }
}

enum SharedFile {
    static let name = "widget.json"

    static func write(_ snapshot: WidgetSnapshot) {
        guard let dir = AppGroup.containerURL else { return }
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        if let data = try? e.encode(snapshot) {
            try? data.write(to: dir.appendingPathComponent(name), options: .atomic)
        }
    }

    static func read() -> WidgetSnapshot? {
        guard let dir = AppGroup.containerURL,
              let data = try? Data(contentsOf: dir.appendingPathComponent(name)) else { return nil }
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return try? d.decode(WidgetSnapshot.self, from: data)
    }
}
