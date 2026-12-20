import SwiftUI
import UIKit

extension UIColor {
    convenience init(hex: String, alpha: CGFloat = 1) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r, g, b: CGFloat
        if s.count == 6 {
            r = CGFloat((v >> 16) & 0xFF) / 255
            g = CGFloat((v >> 8) & 0xFF) / 255
            b = CGFloat(v & 0xFF) / 255
        } else {
            r = 0.5; g = 0.5; b = 0.5
        }
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }
}

extension Color {
    init(hex: String) { self.init(uiColor: UIColor(hex: hex)) }

    static func dynamic(_ light: String, _ dark: String) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

enum Theme {
    static let bg = Color.dynamic("#F2F4F3", "#060809")
    static let card = Color.dynamic("#FFFFFF", "#121719")
    static let card2 = Color.dynamic("#EBF0EE", "#1B2226")
    static let stroke = Color.dynamic("#E1E7E4", "#242D32")
    static let brand = Color.dynamic("#0B8A67", "#2FD8A8")
    static let spend = Color.dynamic("#D92D33", "#FF6B6E")
    static let income = Color.dynamic("#0A9466", "#3BE3A4")
    static let warn = Color.dynamic("#C26A00", "#FFC24B")
    static let commit = Color.dynamic("#6544F0", "#A893FF")
    static let muted = Color.dynamic("#5B6B66", "#9AA9A4")

    static let heroColors: [Color] = [Color(hex: "#063F33"), Color(hex: "#0A6E55"), Color(hex: "#10A07B")]
    static let ringColors: [Color] = [Color(hex: "#7CF5CF"), Color(hex: "#FFFFFF")]

    static func money(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}
