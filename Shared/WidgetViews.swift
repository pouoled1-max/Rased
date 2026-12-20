import SwiftUI
import WidgetKit

/// Values a widget shows for a given moment (today, or the day after the snapshot).
struct WidgetFigures {
    var left: Double
    var allowance: Double
    var spentToday: Double
    var remaining: Double
    var daysToPayday: Int
    var stale: Bool

    init(_ s: WidgetSnapshot, at date: Date) {
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: s.generatedAt), to: cal.startOfDay(for: date)).day ?? 0
        remaining = s.remaining
        if days <= 0 {
            left = s.leftToday
            allowance = s.allowanceToday
            spentToday = s.spentToday
            daysToPayday = s.daysToPayday
            stale = false
        } else {
            let daysLeft = max(1, s.daysLeft - days)
            allowance = max(0, s.remaining) / Double(daysLeft)
            left = allowance
            spentToday = 0
            daysToPayday = max(0, s.daysToPayday - days)
            stale = days > 1
        }
    }

    var progress: Double { allowance > 0 ? max(0, min(1, left / allowance)) : 0 }
}

enum WFmt {
    static func t(_ s: WidgetSnapshot, _ ar: String, _ en: String) -> String { s.arabic ? ar : en }

    static func number(_ v: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.numberStyle = .decimal
        f.groupingSeparator = ","
        f.usesGroupingSeparator = true
        f.maximumFractionDigits = abs(v) < 100 && v.rounded() != v ? 1 : 0
        return f.string(from: NSNumber(value: abs(v))) ?? "\(Int(v))"
    }

    static func money(_ v: Double, _ s: WidgetSnapshot) -> String {
        if s.hideAmounts { return "••••" }
        let sign = v < 0 ? "−" : ""
        return s.arabic ? "\(sign)\(number(v)) \(s.currency)" : "\(sign)\(s.currency) \(number(v))"
    }

    static func days(_ n: Int, _ s: WidgetSnapshot) -> String {
        if !s.arabic { return n == 1 ? "1 day" : "\(n) days" }
        switch n {
        case 0: return "اليوم"
        case 1: return "يوم"
        case 2: return "يومين"
        case 3...10: return "\(n) أيام"
        default: return "\(n) يوم"
        }
    }
}

struct RasedWidgetView: View {
    let snapshot: WidgetSnapshot?
    let date: Date
    let family: WidgetFamily

    var body: some View {
        Group {
            if let s = snapshot {
                content(s, WidgetFigures(s, at: date))
                    .environment(\.layoutDirection, s.arabic ? .rightToLeft : .leftToRight)
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "gauge.with.dots.needle.67percent").font(.title2)
                    Text("افتح راصد").font(.caption.weight(.bold))
                }
                .foregroundStyle(family == .systemSmall || family == .systemMedium ? .white : .primary)
            }
        }
    }

    @ViewBuilder
    func content(_ s: WidgetSnapshot, _ f: WidgetFigures) -> some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: f.progress) {
                Image(systemName: "gauge.with.dots.needle.50percent")
            } currentValueLabel: {
                Text(s.hideAmounts ? "••" : WFmt.number(max(0, f.left))).font(.system(.body, design: .rounded).weight(.bold))
            }
            .gaugeStyle(.accessoryCircular)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(WFmt.t(s, "متاح اليوم", "Left today")).font(.caption2.weight(.semibold))
                Text(WFmt.money(f.left, s)).font(.system(.title3, design: .rounded).weight(.bold)).minimumScaleFactor(0.6)
                Gauge(value: f.progress) { EmptyView() }.gaugeStyle(.accessoryLinearCapacity)
                Text(WFmt.t(s, "باقي الدورة \(WFmt.money(f.remaining, s))", "Cycle \(WFmt.money(f.remaining, s))")).font(.caption2)
            }
        case .accessoryInline:
            Text(WFmt.t(s, "متاح اليوم \(WFmt.money(f.left, s))", "Left today \(WFmt.money(f.left, s))"))
        case .systemMedium:
            HStack(spacing: 14) {
                hero(s, f)
                VStack(alignment: .leading, spacing: 7) {
                    line(s, "creditcard.fill", WFmt.t(s, "صرفت اليوم", "Spent today"), WFmt.money(f.spentToday, s))
                    line(s, "chart.pie.fill", WFmt.t(s, "باقي الدورة", "Left this cycle"), WFmt.money(f.remaining, s))
                    line(s, "calendar", WFmt.t(s, "الراتب بعد", "Payday in"), WFmt.days(f.daysToPayday, s))
                    if let name = s.nextBillName, let amount = s.nextBillAmount {
                        line(s, "pin.fill", name, WFmt.money(amount, s))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(.white)
        default:
            hero(s, f)
                .foregroundStyle(.white)
        }
    }

    func hero(_ s: WidgetSnapshot, _ f: WidgetFigures) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: "gauge.with.dots.needle.67percent").font(.caption2.weight(.bold))
                Text(f.left >= 0 ? WFmt.t(s, "متاح اليوم", "Left today") : WFmt.t(s, "تجاوزت بـ", "Over by"))
                    .font(.caption.weight(.semibold))
            }
            .opacity(0.9)
            Spacer(minLength: 0)
            Text(s.hideAmounts ? "••••" : WFmt.number(abs(f.left)))
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(s.currency).font(.caption.weight(.semibold)).opacity(0.8)
            Spacer(minLength: 0)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.22))
                    Capsule().fill(.white).frame(width: max(6, geo.size.width * f.progress))
                }
            }
            .frame(height: 6)
            Text(WFmt.t(s, "من \(WFmt.money(f.allowance, s))", "of \(WFmt.money(f.allowance, s))"))
                .font(.caption2.weight(.medium)).opacity(0.85).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    func line(_ s: WidgetSnapshot, _ symbol: String, _ title: String, _ value: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.caption2).frame(width: 14).opacity(0.85)
            Text(title).font(.caption2).opacity(0.85).lineLimit(1)
            Spacer(minLength: 2)
            Text(value).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}

struct WidgetHeroBackground: View {
    var body: some View {
        LinearGradient(colors: Theme.heroColors, startPoint: .bottomLeading, endPoint: .topTrailing)
    }
}
