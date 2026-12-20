import Foundation

// MARK: - Language

enum Lang {
    static var current: AppLanguage = .ar
    static var isArabic: Bool { current == .ar }

    static var locale: Locale {
        isArabic ? Locale(identifier: "ar_SA@calendar=gregorian;numbers=latn") : Locale(identifier: "en_US")
    }
}

/// Arabic / English pair, picked by the app language.
func T(_ ar: String, _ en: String) -> String { Lang.isArabic ? ar : en }

// MARK: - Numbers and dates

enum Fmt {
    static var currency: String { T("ر.س", "SAR") }

    private static let grouped: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.numberStyle = .decimal
        f.usesGroupingSeparator = true
        f.groupingSeparator = ","
        f.decimalSeparator = "."
        return f
    }()

    /// 1234.5 → "1,234.50"; 1200 → "1,200"; big numbers drop the decimals.
    static func number(_ value: Double, decimals: Int? = nil) -> String {
        let v = abs(value)
        let digits: Int
        if let decimals { digits = decimals }
        else if v >= 1000 || v.rounded() == v { digits = 0 }
        else { digits = 2 }
        grouped.minimumFractionDigits = digits
        grouped.maximumFractionDigits = digits
        return grouped.string(from: NSNumber(value: v)) ?? String(format: "%.\(digits)f", v)
    }

    static func money(_ value: Double, decimals: Int? = nil, sign: Bool = false) -> String {
        let n = number(value, decimals: decimals)
        let s = sign ? (value < 0 ? "−" : "+") : (value < 0 ? "−" : "")
        return Lang.isArabic ? "\(s)\(n) \(currency)" : "\(s)\(currency) \(n)"
    }

    /// Short form for charts and tiles: 12.4K / 12.4 ألف.
    static func compact(_ value: Double) -> String {
        let v = abs(value)
        let s = value < 0 ? "−" : ""
        if v >= 1_000_000 { return s + String(format: "%.1f", v / 1_000_000) + T(" مليون", "M") }
        if v >= 10_000 { return s + String(format: "%.1f", v / 1000) + T(" ألف", "K") }
        return s + number(v, decimals: 0)
    }

    static func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }

    private static func formatter(_ format: String, hijri: Bool = false) -> DateFormatter {
        let f = DateFormatter()
        if hijri {
            f.calendar = Calendar(identifier: .islamicUmmAlQura)
            f.locale = Lang.isArabic ? Locale(identifier: "ar_SA@numbers=latn") : Locale(identifier: "en_US@calendar=islamic-umalqura")
        } else {
            f.calendar = Calendar(identifier: .gregorian)
            f.locale = Lang.locale
        }
        f.timeZone = .current
        f.setLocalizedDateFormatFromTemplate(format)
        return f
    }

    static func date(_ d: Date, _ template: String = "EEEEdMMMM") -> String { formatter(template).string(from: d) }
    static func shortDate(_ d: Date) -> String { formatter("dMMM").string(from: d) }
    static func time(_ d: Date) -> String { formatter("jmm").string(from: d) }
    static func hijri(_ d: Date) -> String { formatter("dMMMMy", hijri: true).string(from: d) }
    static func weekday(_ d: Date) -> String { formatter("EEEE").string(from: d) }
    static func monthYear(_ d: Date) -> String { formatter("MMMMy").string(from: d) }
    static func weekdayName(_ index: Int) -> String {
        // index: 1 = Sunday … 7 = Saturday
        var c = Calendar(identifier: .gregorian)
        c.locale = Lang.locale
        let names = Lang.isArabic ? ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"] : c.weekdaySymbols
        return names[(index - 1) % 7]
    }
    static func shortWeekdayName(_ index: Int) -> String {
        let ar = ["أحد", "اثنين", "ثلاثاء", "أربعاء", "خميس", "جمعة", "سبت"]
        let en = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        return (Lang.isArabic ? ar : en)[(index - 1) % 7]
    }

    /// "today", "yesterday", or the date.
    static func dayTitle(_ d: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(d) { return T("اليوم", "Today") }
        if cal.isDateInYesterday(d) { return T("أمس", "Yesterday") }
        return date(d, "EEEEdMMMM")
    }

    static func days(_ n: Int) -> String {
        if Lang.isArabic {
            switch n {
            case 0: return "اليوم"
            case 1: return "يوم"
            case 2: return "يومين"
            case 3...10: return "\(n) أيام"
            default: return "\(n) يوم"
            }
        }
        return n == 1 ? "1 day" : "\(n) days"
    }

    static func inDays(_ n: Int) -> String {
        if n <= 0 { return T("اليوم", "today") }
        if n == 1 { return T("بكرة", "tomorrow") }
        return T("بعد \(days(n))", "in \(n) days")
    }

    static func greeting(_ d: Date = Date()) -> String {
        let h = Calendar.current.component(.hour, from: d)
        switch h {
        case 4..<12: return T("صباح الخير", "Good morning")
        case 12..<17: return T("مساء النور", "Good afternoon")
        default: return T("مساء الخير", "Good evening")
        }
    }
}

extension Double {
    var cents: Double { (self * 100).rounded() / 100 }
}
