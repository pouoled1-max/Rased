import Foundation

struct Insight: Identifiable, Hashable {
    let id: String
    let symbol: String
    let colorHex: String
    let text: String
}

/// Short, plain-language observations shown on Home and Insights.
enum InsightMaker {
    static func make(_ store: Store, info: CycleInfo, now: Date = Date()) -> [Insight] {
        let cal = Engine.calendar
        var out: [Insight] = []
        let txs = store.transactions

        // Projection to the end of the cycle.
        if info.dayIndex >= 3 && info.budget > 0 {
            let projected = info.spent / Double(info.dayIndex) * Double(info.daysTotal)
            if projected > info.budget * 1.05 {
                out.append(Insight(id: "projection", symbol: "chart.line.uptrend.xyaxis", colorHex: "#E5484D",
                                   text: T("بهذا المعدل بتصرف \(Fmt.money(projected)) بنهاية الدورة، أعلى من ميزانيتك بـ \(Fmt.money(projected - info.budget)).",
                                           "At this pace you'll spend \(Fmt.money(projected)) this cycle, \(Fmt.money(projected - info.budget)) over budget.")))
            } else {
                out.append(Insight(id: "projection", symbol: "checkmark.seal.fill", colorHex: "#10B981",
                                   text: T("بهذا المعدل بتوفّر تقريباً \(Fmt.money(info.budget - projected)) من ميزانية الدورة.",
                                           "At this pace you'll finish about \(Fmt.money(info.budget - projected)) under budget.")))
            }
        }

        // Category vs the same point of the previous cycle.
        let prevStart = cal.date(byAdding: .month, value: -1, to: info.start) ?? info.start
        let prevSamePoint = cal.date(byAdding: .day, value: info.dayIndex, to: prevStart) ?? info.start
        let current = byCat(txs, info.start, info.end)
        let before = byCat(txs, prevStart, min(prevSamePoint, info.start))
        let changes: [(String, Double, Double)] = current.compactMap { (k, v) -> (String, Double, Double)? in
            guard let b = before[k], b > 50, v > 50 else { return nil }
            return (k, (v - b) / b, v)
        }
        if let best = changes.max(by: { abs($0.1) < abs($1.1) }), abs(best.1) >= 0.25 {
            let (cat, change, amount) = best
            let c = store.category(cat)
            let name = Lang.isArabic ? c.nameAR : c.nameEN
            out.append(Insight(id: "cat-change", symbol: change > 0 ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill",
                               colorHex: change > 0 ? "#F59E0B" : "#10B981",
                               text: change > 0
                                ? T("صرفك على \(name) أعلى بـ \(Fmt.percent(change)) من نفس الوقت الدورة الماضية (\(Fmt.money(amount))).",
                                    "\(name) is up \(Fmt.percent(change)) vs the same point last cycle (\(Fmt.money(amount))).")
                                : T("صرفك على \(name) أقل بـ \(Fmt.percent(-change)) من الدورة الماضية 👏",
                                    "\(name) is down \(Fmt.percent(-change)) vs last cycle 👏")))
        }

        // Top category share.
        let cats = Engine.byCategory(txs, from: info.start, to: info.end)
        let total = cats.reduce(0) { $0 + $1.total }
        if let top = cats.first, total > 0 {
            let c = store.category(top.key)
            out.append(Insight(id: "top-cat", symbol: c.symbol, colorHex: c.colorHex,
                               text: T("\(c.nameAR) أكبر بند هذه الدورة: \(Fmt.money(top.total)) (\(Fmt.percent(top.total / total)) من صرفك).",
                                       "\(c.nameEN) is your biggest item: \(Fmt.money(top.total)) (\(Fmt.percent(top.total / total)) of spending).")))
        }

        // Most expensive weekday over the last 60 days.
        if let from = cal.date(byAdding: .day, value: -60, to: now), !txs.isEmpty {
            let wd = Engine.byWeekday(txs, from: from, to: Date())
            if let best = wd.max(by: { $0.value < $1.value }), best.value > 0 {
                let day = best.key, avg = best.value
                out.append(Insight(id: "weekday", symbol: "calendar", colorHex: "#6366F1",
                                   text: T("أكثر يوم تصرف فيه: \(Fmt.weekdayName(day)) بمتوسط \(Fmt.money(avg)).",
                                           "You spend the most on \(Fmt.weekdayName(day))s: \(Fmt.money(avg)) on average.")))
            }
        }

        // Subscriptions cost.
        let subs = store.commitments.filter { $0.active && ($0.type == .subscription || $0.categoryID == Cat.subscriptions) }
        if !subs.isEmpty {
            let monthly = subs.reduce(0) { $0 + Engine.monthlyCost($1) }
            out.append(Insight(id: "subs", symbol: "play.rectangle.fill", colorHex: "#E11D48",
                               text: T("اشتراكاتك تكلفك \(Fmt.money(monthly)) شهرياً (\(Fmt.money(monthly * 12)) بالسنة).",
                                       "Subscriptions cost you \(Fmt.money(monthly)) a month (\(Fmt.money(monthly * 12)) a year).")))
        }

        // Delivery + restaurants share.
        let eatOut = (current[Cat.food] ?? 0) + (current[Cat.delivery] ?? 0) + (current[Cat.coffee] ?? 0)
        if total > 0, eatOut / total > 0.3 {
            out.append(Insight(id: "eatout", symbol: "fork.knife", colorHex: "#F97316",
                               text: T("الأكل برّا (مطاعم وتوصيل وقهوة) = \(Fmt.percent(eatOut / total)) من صرفك هذه الدورة.",
                                       "Eating out (restaurants, delivery, coffee) is \(Fmt.percent(eatOut / total)) of your spending.")))
        }
        return out
    }

    private static func byCat(_ txs: [Transaction], _ from: Date, _ to: Date) -> [String: Double] {
        var out: [String: Double] = [:]
        for t in Engine.spending(txs, from: from, to: to) { out[t.categoryID, default: 0] += t.spendValue }
        return out
    }
}
