import Foundation

// Budget cycle maths and spending analytics. Works on plain arrays so it can run anywhere.

struct DueItem: Identifiable, Hashable {
    let id: String
    let commitment: Commitment
    let date: Date
    var amount: Double { commitment.amount }
}

struct CycleInfo {
    var start: Date
    var end: Date            // exclusive
    var daysTotal: Int
    var dayIndex: Int        // 1-based day of the cycle
    var daysLeft: Int        // including today
    var budget: Double
    var spent: Double        // flexible spending this cycle
    var spentToday: Double
    var spentBeforeToday: Double
    var allowanceToday: Double
    var leftToday: Double
    var remaining: Double
    var expectedByNow: Double
    var income: Double
    var commitmentsPaid: Double
    var due: [DueItem]
    var dueTotal: Double
    var daysToPayday: Int

    var progress: Double { budget > 0 ? min(1.5, spent / budget) : 0 }
    var pace: Double { spent - expectedByNow }   // > 0 means ahead of plan (spending too fast)
    var todayProgress: Double { allowanceToday > 0 ? max(0, leftToday) / allowanceToday : 0 }
    var allowanceTomorrow: Double {
        let left = daysLeft - 1
        guard left > 0 else { return 0 }
        return max(0, (budget - spent) / Double(left))
    }
}

struct DayTotal: Identifiable, Hashable {
    var id: Date { day }
    let day: Date
    let total: Double
}

struct NamedTotal: Identifiable, Hashable {
    var id: String { key }
    let key: String
    let name: String
    let total: Double
    let count: Int
}

struct CycleSummary: Identifiable, Hashable {
    var id: Date { start }
    let start: Date
    let end: Date
    let spent: Double
    let income: Double
}

enum Engine {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.firstWeekday = 1
        return c
    }

    // MARK: Cycle bounds

    /// Nominal pay-day for the month containing `date`, clamped to the month length.
    static func payday(inMonthOf date: Date, day: Int) -> Date {
        let cal = calendar
        var comps = cal.dateComponents([.year, .month], from: date)
        let range = cal.range(of: .day, in: .month, for: cal.date(from: comps) ?? date) ?? 1..<29
        comps.day = min(max(1, day), range.count)
        return cal.startOfDay(for: cal.date(from: comps) ?? date)
    }

    static func nominalStart(for date: Date, payday day: Int) -> Date {
        let cal = calendar
        let thisMonth = payday(inMonthOf: date, day: day)
        if cal.startOfDay(for: date) >= thisMonth { return thisMonth }
        let prev = cal.date(byAdding: .month, value: -1, to: date) ?? date
        return payday(inMonthOf: prev, day: day)
    }

    /// Cycle containing `date`. A salary that lands up to 5 days early starts the new cycle that day.
    static func cycle(for date: Date, payday day: Int, salaries: [Date]) -> (start: Date, end: Date) {
        let cal = calendar
        var start = nominalStart(for: date, payday: day)
        let nextNominal = payday(inMonthOf: cal.date(byAdding: .month, value: 1, to: start) ?? start, day: day)
        let today = cal.startOfDay(for: date)
        // Early salary for the next cycle already arrived?
        if let early = salaries.map({ cal.startOfDay(for: $0) })
            .filter({ $0 < nextNominal && $0 >= (cal.date(byAdding: .day, value: -5, to: nextNominal) ?? nextNominal) && $0 <= today })
            .min() {
            let followingNominal = payday(inMonthOf: cal.date(byAdding: .month, value: 1, to: nextNominal) ?? nextNominal, day: day)
            return (early, followingNominal)
        }
        // Did this cycle start early?
        if let early = salaries.map({ cal.startOfDay(for: $0) })
            .filter({ $0 < start && $0 >= (cal.date(byAdding: .day, value: -5, to: start) ?? start) })
            .min() {
            start = early
        }
        return (start, nextNominal)
    }

    static func days(from a: Date, to b: Date) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: a), to: calendar.startOfDay(for: b)).day ?? 0
    }

    // MARK: Cycle info

    static func cycleInfo(now: Date = Date(), settings: Settings, transactions: [Transaction],
                          commitments: [Commitment], excludedAccounts: Set<String>) -> CycleInfo {
        let cal = calendar
        let salaries = transactions.filter { $0.categoryID == Cat.salary && !$0.excluded }.map(\.date)
        let bounds = cycle(for: now, payday: settings.payday, salaries: salaries)
        let today = cal.startOfDay(for: now)
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today) ?? now
        let daysTotal = max(1, days(from: bounds.start, to: bounds.end))
        let dayIndex = min(daysTotal, max(1, days(from: bounds.start, to: today) + 1))
        let daysLeft = max(1, daysTotal - dayIndex + 1)

        var spent = 0.0, spentToday = 0.0, income = 0.0, commitmentsPaid = 0.0
        for t in transactions where t.date >= bounds.start && t.date < bounds.end {
            if let acc = t.accountID, excludedAccounts.contains(acc) { continue }
            if t.isIncome { income += t.amount; continue }
            let v = t.spendValue
            guard v != 0 else { continue }
            if t.commitmentID != nil { commitmentsPaid += v; continue }
            spent += v
            if t.date >= today && t.date < tomorrow { spentToday += v }
        }
        let budget = max(0, settings.monthlyBudget)
        let spentBefore = spent - spentToday
        let allowance = max(0, (budget - spentBefore) / Double(daysLeft))
        let due = dueItems(commitments: commitments, from: today, to: bounds.end)
        return CycleInfo(
            start: bounds.start, end: bounds.end, daysTotal: daysTotal, dayIndex: dayIndex, daysLeft: daysLeft,
            budget: budget, spent: spent, spentToday: spentToday, spentBeforeToday: spentBefore,
            allowanceToday: allowance, leftToday: allowance - spentToday, remaining: budget - spent,
            expectedByNow: budget * Double(dayIndex) / Double(daysTotal),
            income: income, commitmentsPaid: commitmentsPaid, due: due,
            dueTotal: due.reduce(0) { $0 + $1.amount },
            daysToPayday: max(0, days(from: today, to: bounds.end)))
    }

    // MARK: Commitments

    static func advance(_ date: Date, by f: Frequency, times: Int = 1) -> Date {
        let cal = calendar
        switch f {
        case .weekly: return cal.date(byAdding: .day, value: 7 * times, to: date) ?? date
        case .monthly: return cal.date(byAdding: .month, value: times, to: date) ?? date
        case .quarterly: return cal.date(byAdding: .month, value: 3 * times, to: date) ?? date
        case .yearly: return cal.date(byAdding: .year, value: times, to: date) ?? date
        }
    }

    static func dueItems(commitments: [Commitment], from: Date, to: Date) -> [DueItem] {
        var out: [DueItem] = []
        for c in commitments where c.active {
            var d = c.nextDue
            var guardCount = 0
            var paidCount = c.installmentsPaid
            while d < to && guardCount < 60 {
                if let total = c.installmentsTotal, paidCount >= total { break }
                if d >= calendar.date(byAdding: .day, value: -45, to: from)! {
                    out.append(DueItem(id: "\(c.id)-\(d.timeIntervalSince1970)", commitment: c, date: d))
                }
                d = advance(d, by: c.frequency)
                paidCount += 1
                guardCount += 1
            }
        }
        return out.sorted { $0.date < $1.date }
    }

    static func monthlyCost(_ c: Commitment) -> Double {
        switch c.frequency {
        case .weekly: return c.amount * 52 / 12
        case .monthly: return c.amount
        case .quarterly: return c.amount / 3
        case .yearly: return c.amount / 12
        }
    }

    // MARK: Analytics

    static func spending(_ txs: [Transaction], from: Date, to: Date, includeCommitments: Bool = true) -> [Transaction] {
        txs.filter { $0.date >= from && $0.date < to && $0.spendValue != 0 && (includeCommitments || $0.commitmentID == nil) }
    }

    static func dailyTotals(_ txs: [Transaction], from: Date, to: Date) -> [DayTotal] {
        let cal = calendar
        var map: [Date: Double] = [:]
        for t in spending(txs, from: from, to: to) {
            map[cal.startOfDay(for: t.date), default: 0] += t.spendValue
        }
        var out: [DayTotal] = []
        var d = cal.startOfDay(for: from)
        let end = min(to, cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date()))!)
        while d < end {
            out.append(DayTotal(day: d, total: map[d] ?? 0))
            d = cal.date(byAdding: .day, value: 1, to: d)!
        }
        return out
    }

    static func cumulative(_ txs: [Transaction], from: Date, to: Date, upTo: Date? = nil) -> [Double] {
        let totals = dailyTotals(txs, from: from, to: upTo ?? to)
        var running = 0.0
        return totals.map { (d: DayTotal) -> Double in
            running += d.total
            return running
        }
    }

    static func byCategory(_ txs: [Transaction], from: Date, to: Date) -> [NamedTotal] {
        var sums: [String: (Double, Int)] = [:]
        for t in spending(txs, from: from, to: to) {
            let cur = sums[t.categoryID] ?? (0, 0)
            sums[t.categoryID] = (cur.0 + t.spendValue, cur.1 + 1)
        }
        return sums.map { NamedTotal(key: $0.key, name: $0.key, total: $0.value.0, count: $0.value.1) }
            .filter { $0.total > 0.004 }
            .sorted { $0.total > $1.total }
    }

    static func byMerchant(_ txs: [Transaction], from: Date, to: Date) -> [NamedTotal] {
        var sums: [String: (String, Double, Int)] = [:]
        for t in spending(txs, from: from, to: to) where t.flow == .expense {
            let key = Categorizer.merchantKey(t.merchant).isEmpty ? t.merchant : Categorizer.merchantKey(t.merchant)
            let cur = sums[key] ?? (t.merchant, 0, 0)
            sums[key] = (cur.0, cur.1 + t.spendValue, cur.2 + 1)
        }
        return sums.map { NamedTotal(key: $0.key, name: $0.value.0, total: $0.value.1, count: $0.value.2) }
            .sorted { $0.total > $1.total }
    }

    /// Average spend per weekday (1 = Sunday).
    static func byWeekday(_ txs: [Transaction], from: Date, to: Date) -> [Int: Double] {
        let cal = calendar
        let days = dailyTotals(txs, from: from, to: to)
        var sum: [Int: Double] = [:], count: [Int: Int] = [:]
        for d in days {
            let w = cal.component(.weekday, from: d.day)
            sum[w, default: 0] += d.total
            count[w, default: 0] += 1
        }
        var out: [Int: Double] = [:]
        for w in 1...7 { out[w] = (sum[w] ?? 0) / Double(max(1, count[w] ?? 0)) }
        return out
    }

    static func byHour(_ txs: [Transaction], from: Date, to: Date) -> [Int: Double] {
        let cal = calendar
        var out: [Int: Double] = [:]
        for t in spending(txs, from: from, to: to) where t.flow == .expense && t.source != .manual {
            out[cal.component(.hour, from: t.date), default: 0] += t.spendValue
        }
        return out
    }

    static func income(_ txs: [Transaction], from: Date, to: Date) -> Double {
        txs.filter { $0.date >= from && $0.date < to && $0.isIncome }.reduce(0) { $0 + $1.amount }
    }

    static func pastCycles(_ count: Int, settings: Settings, transactions: [Transaction], now: Date = Date()) -> [CycleSummary] {
        let salaries = transactions.filter { $0.categoryID == Cat.salary }.map(\.date)
        var out: [CycleSummary] = []
        var ref = now
        for _ in 0..<count {
            let b = cycle(for: ref, payday: settings.payday, salaries: salaries)
            let spent = spending(transactions, from: b.start, to: b.end).reduce(0) { $0 + $1.spendValue }
            out.append(CycleSummary(start: b.start, end: b.end, spent: spent, income: income(transactions, from: b.start, to: b.end)))
            ref = calendar.date(byAdding: .day, value: -1, to: b.start) ?? b.start
        }
        return out.reversed()
    }

    struct Records {
        var topDay: DayTotal?
        var biggest: Transaction?
        var noSpendDays: Int = 0
        var longestNoSpendStreak: Int = 0
        var currentNoSpendStreak: Int = 0
        var averagePerDay: Double = 0
        var favorite: NamedTotal?
        var activeDays: Int = 0
    }

    static func records(_ txs: [Transaction], from: Date, to: Date) -> Records {
        var r = Records()
        let days = dailyTotals(txs, from: from, to: to)
        r.topDay = days.max { $0.total < $1.total }.flatMap { $0.total > 0 ? $0 : nil }
        r.biggest = spending(txs, from: from, to: to).filter { $0.flow == .expense }.max { $0.amount < $1.amount }
        var streak = 0
        for d in days {
            if d.total <= 0.004 {
                r.noSpendDays += 1
                streak += 1
                r.longestNoSpendStreak = max(r.longestNoSpendStreak, streak)
            } else {
                streak = 0
                r.activeDays += 1
            }
        }
        r.currentNoSpendStreak = streak
        let total = days.reduce(0) { $0 + $1.total }
        r.averagePerDay = days.isEmpty ? 0 : total / Double(days.count)
        r.favorite = byMerchant(txs, from: from, to: to).max { $0.count < $1.count }
        return r
    }

    // MARK: Recurring payments the user has not added yet

    struct RecurringSuggestion: Identifiable, Hashable {
        var id: String { key }
        let key: String
        let name: String
        let amount: Double
        let categoryID: String
        let dayOfMonth: Int
        let occurrences: Int
    }

    static func recurringSuggestions(_ txs: [Transaction], commitments: [Commitment], now: Date = Date()) -> [RecurringSuggestion] {
        let cal = calendar
        guard let since = cal.date(byAdding: .day, value: -120, to: now) else { return [] }
        let known = Set(commitments.compactMap { $0.matchKeyword.map { SMSParser.fold($0) } } + commitments.map { SMSParser.fold($0.name) })
        var groups: [String: [Transaction]] = [:]
        for t in txs where t.date >= since && t.flow == .expense && !t.excluded && t.commitmentID == nil {
            let key = Categorizer.merchantKey(t.merchant)
            guard !key.isEmpty, t.categoryID != Cat.cash, t.categoryID != Cat.transfers else { continue }
            groups[key, default: []].append(t)
        }
        var out: [RecurringSuggestion] = []
        for (key, list) in groups where list.count >= 2 {
            let months = Set(list.map { cal.dateComponents([.year, .month], from: $0.date) })
            guard months.count >= 2 else { continue }
            let amounts = list.map(\.amount).sorted()
            let median = amounts[amounts.count / 2]
            let similar = list.filter { abs($0.amount - median) <= max(2, median * 0.1) }
            guard similar.count >= 2, Set(similar.map { cal.dateComponents([.year, .month], from: $0.date) }).count >= 2 else { continue }
            let days = similar.map { cal.component(.day, from: $0.date) }
            guard (days.max() ?? 0) - (days.min() ?? 0) <= 6 else { continue }
            let name = list.last?.merchant ?? key
            if known.contains(where: { SMSParser.fold(name).contains($0) || $0.contains(SMSParser.fold(name)) }) { continue }
            out.append(RecurringSuggestion(key: key, name: name, amount: median, categoryID: list.last?.categoryID ?? Cat.other,
                                           dayOfMonth: days.sorted()[days.count / 2], occurrences: similar.count))
        }
        return out.sorted { $0.amount > $1.amount }
    }
}
