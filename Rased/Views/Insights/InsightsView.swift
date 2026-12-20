import SwiftUI
import Charts

enum InsightPeriod: String, CaseIterable, Identifiable {
    case cycle, last, three, year
    var id: String { rawValue }
    var title: String {
        switch self {
        case .cycle: return T("هذه الدورة", "This cycle")
        case .last: return T("الماضية", "Last cycle")
        case .three: return T("٣ دورات", "3 cycles")
        case .year: return T("سنة", "Year")
        }
    }
}

struct InsightsView: View {
    @Environment(Store.self) private var store
    @Environment(AppState.self) private var app
    @State private var period: InsightPeriod = .cycle
    @State private var pickedCategory: String?

    var body: some View {
        let bounds = range
        let from = bounds.0
        let to = bounds.1
        let txs = store.transactions
        let cats = Engine.byCategory(txs, from: from, to: to)
        let total = cats.reduce(0) { $0 + $1.total }
        let income = Engine.income(txs, from: from, to: to)
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 16) {
                        Picker("", selection: $period) {
                            ForEach(InsightPeriod.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)

                        summary(total: total, income: income)
                        donut(cats: cats, total: total)
                        trend.id("trend")
                        weekdays(from: from, to: to)
                        hours(from: from, to: to)
                        merchants(from: from, to: to)
                        records(from: from, to: to)
                        accountsSplit(from: from, to: to)
                    }
                    .padding(16)
                    .padding(.bottom, 30)
                }
                .onAppear {
                    if Screenshot.current == "insights2" {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { proxy.scrollTo("trend", anchor: .top) }
                    }
                }
            }
            .screenBackground()
            .navigationTitle(T("التحليل", "Insights"))
        }
    }

    var range: (Date, Date) {
        let cal = Engine.calendar
        let info = store.cycleInfo()
        let salaries = store.transactions.filter { $0.categoryID == Cat.salary }.map(\.date)
        switch period {
        case .cycle: return (info.start, info.end)
        case .last:
            let prev = Engine.cycle(for: cal.date(byAdding: .day, value: -1, to: info.start)!, payday: store.settings.payday, salaries: salaries)
            return (prev.start, info.start)
        case .three:
            let c = Engine.pastCycles(3, settings: store.settings, transactions: store.transactions)
            return (c.first?.start ?? info.start, info.end)
        case .year:
            return (cal.date(byAdding: .year, value: -1, to: Date())!, info.end)
        }
    }

    // MARK: Summary

    func summary(total: Double, income: Double) -> some View {
        let saved = income - total
        let rate = income > 0 ? saved / income : 0
        return HStack(spacing: 12) {
            StatTile(symbol: "arrow.up.right", title: T("المصروف", "Spent"), value: total, tint: Theme.spend)
            StatTile(symbol: "arrow.down.left", title: T("الدخل", "Income"), value: income, tint: Theme.income)
            StatTile(symbol: "banknote", title: T("الادخار", "Saved"), value: nil,
                     text: income > 0 ? Fmt.percent(rate) : "—",
                     caption: income > 0 ? (rate >= 0.2 ? T("ممتاز 👏", "Great 👏") : (rate >= 0 ? T("حاول توصل ٢٠٪", "Aim for 20%") : T("صرفت أكثر من دخلك", "Spent more than income"))) : nil,
                     tint: rate >= 0.2 ? Theme.income : Theme.warn)
        }
    }

    // MARK: Donut

    func donut(cats: [NamedTotal], total: Double) -> some View {
        CardBox {
            Text(T("وين راحت فلوسك", "Where your money went")).font(.headline)
            if cats.isEmpty {
                EmptyState(symbol: "chart.pie", title: T("ما فيه صرف في هذه الفترة", "No spending in this period"))
            } else {
                let top = Array(cats.prefix(7))
                let restTotal = cats.dropFirst(7).reduce(0) { $0 + $1.total }
                let slices = top + (restTotal > 0 ? [NamedTotal(key: "rest", name: "rest", total: restTotal, count: 0)] : [])
                ZStack {
                    Chart(slices) { s in
                        SectorMark(angle: .value("SAR", s.total), innerRadius: .ratio(0.64), angularInset: 1.5)
                            .cornerRadius(4)
                            .foregroundStyle(s.key == "rest" ? Theme.muted : Color(hex: store.category(s.key).colorHex))
                            .opacity(pickedCategory == nil || pickedCategory == s.key ? 1 : 0.35)
                    }
                    .frame(height: 220)
                    VStack(spacing: 2) {
                        if let p = pickedCategory, let s = slices.first(where: { $0.key == p }) {
                            Text(p == "rest" ? T("أخرى", "Others") : (Lang.isArabic ? store.category(p).nameAR : store.category(p).nameEN))
                                .font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                            Money(value: s.total, font: Theme.money(22), decimals: 0)
                            Text(Fmt.percent(s.total / max(1, total))).font(.caption).foregroundStyle(Theme.muted)
                        } else {
                            Text(T("المجموع", "Total")).font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                            Money(value: total, font: Theme.money(22), decimals: 0)
                            Text(T("\(cats.count) أقسام", "\(cats.count) categories")).font(.caption).foregroundStyle(Theme.muted)
                        }
                    }
                }
                VStack(spacing: 10) {
                    ForEach(cats) { c in
                        let cat = store.category(c.key)
                        Button {
                            withAnimation { pickedCategory = pickedCategory == c.key ? nil : c.key }
                        } label: {
                            HStack(spacing: 10) {
                                CategoryIcon(category: cat, size: 32)
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(Lang.isArabic ? cat.nameAR : cat.nameEN).font(.subheadline.weight(.semibold))
                                        Text("· \(c.count)").font(.caption).foregroundStyle(Theme.muted)
                                        Spacer()
                                        Money(value: c.total, font: .subheadline.weight(.bold), decimals: 0)
                                    }
                                    HStack(spacing: 6) {
                                        Bar(value: c.total / max(1, cats.first?.total ?? 1), color: Color(hex: cat.colorHex), height: 5)
                                        Text(Fmt.percent(c.total / max(1, total))).font(.caption2.weight(.semibold)).foregroundStyle(Theme.muted)
                                            .frame(width: 36, alignment: .trailing)
                                    }
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                app.activityCategory = c.key
                                app.activityPeriod = period == .cycle ? .cycle : (period == .last ? .lastCycle : .all)
                                app.tab = .activity
                            } label: { Label(T("عرض العمليات", "Show transactions"), systemImage: "list.bullet") }
                        }
                    }
                }
            }
        }
    }

    // MARK: Trend

    var trend: some View {
        let cycles = Engine.pastCycles(6, settings: store.settings, transactions: store.transactions)
        return CardBox {
            Text(T("آخر ٦ دورات", "Last 6 cycles")).font(.headline)
            Chart {
                ForEach(cycles) { c in
                    BarMark(x: .value("Cycle", Fmt.date(c.start, "MMM")), y: .value("SAR", c.income), width: .ratio(0.38))
                        .foregroundStyle(Theme.income.opacity(0.85))
                        .position(by: .value("Type", "in"))
                    BarMark(x: .value("Cycle", Fmt.date(c.start, "MMM")), y: .value("SAR", c.spent), width: .ratio(0.38))
                        .foregroundStyle(Theme.spend.opacity(0.85))
                        .position(by: .value("Type", "out"))
                }
                RuleMark(y: .value("Budget", store.settings.monthlyBudget))
                    .foregroundStyle(Theme.warn)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { v in
                    AxisGridLine().foregroundStyle(Theme.stroke)
                    AxisValueLabel { if let d = v.as(Double.self) { Text(Fmt.compact(d)).font(.caption2) } }
                }
            }
            .frame(height: 190)
            .environment(\.layoutDirection, .leftToRight)
            HStack(spacing: 14) {
                legend(T("دخل", "Income"), Theme.income)
                legend(T("مصروف", "Spent"), Theme.spend)
                legend(T("الميزانية", "Budget"), Theme.warn)
            }
        }
    }

    func legend(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 12, height: 8)
            Text(title).font(.caption).foregroundStyle(Theme.muted)
        }
    }

    // MARK: Weekdays

    func weekdays(from: Date, to: Date) -> some View {
        let avg = Engine.byWeekday(store.transactions, from: from, to: to)
        let maxDay = avg.max { $0.value < $1.value }?.key
        return CardBox {
            HStack {
                Text(T("متوسط صرفك حسب اليوم", "Average by weekday")).font(.headline)
                Spacer()
                if let d = maxDay, (avg[d] ?? 0) > 0 {
                    Pill(text: Fmt.weekdayName(d), symbol: "flame.fill", color: Theme.spend)
                }
            }
            Chart {
                ForEach(1...7, id: \.self) { w in
                    BarMark(x: .value("Day", Fmt.shortWeekdayName(w)), y: .value("SAR", avg[w] ?? 0))
                        .foregroundStyle(w == maxDay ? Theme.spend : Theme.brand.opacity(0.75))
                        .cornerRadius(5)
                }
            }
            .chartYAxis(.hidden)
            .frame(height: 150)
            .environment(\.layoutDirection, Lang.isArabic ? .rightToLeft : .leftToRight)
        }
    }

    // MARK: Hours

    func hours(from: Date, to: Date) -> some View {
        let byHour = Engine.byHour(store.transactions, from: from, to: to)
        let buckets: [(String, ClosedRange<Int>)] = [
            (T("الفجر", "Early"), 0...5), (T("الصباح", "Morning"), 6...11), (T("الظهر", "Afternoon"), 12...16),
            (T("المغرب", "Evening"), 17...20), (T("الليل", "Night"), 21...23),
        ]
        let values: [(String, Double)] = buckets.map { b -> (String, Double) in
            var sum = 0.0
            for h in b.1 { sum += byHour[h] ?? 0 }
            return (b.0, sum)
        }
        let maxV = values.map(\.1).max() ?? 0
        return CardBox {
            Text(T("متى تصرف؟", "When do you spend?")).font(.headline)
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(values, id: \.0) { v in
                    VStack(spacing: 6) {
                        Text(store.settings.hideAmounts ? "" : Fmt.compact(v.1)).font(.caption2.weight(.semibold)).foregroundStyle(Theme.muted)
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(v.1 == maxV && maxV > 0 ? Theme.commit : Theme.commit.opacity(0.35))
                            .frame(height: max(6, 110 * (maxV > 0 ? v.1 / maxV : 0)))
                        Text(v.0).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 150, alignment: .bottom)
        }
    }

    // MARK: Merchants

    func merchants(from: Date, to: Date) -> some View {
        let list = Array(Engine.byMerchant(store.transactions, from: from, to: to).prefix(8))
        return CardBox {
            Text(T("أكثر التجار", "Top merchants")).font(.headline)
            if list.isEmpty {
                Text(T("لا يوجد", "None")).foregroundStyle(Theme.muted)
            }
            ForEach(Array(list.enumerated()), id: \.element.id) { i, m in
                HStack(spacing: 12) {
                    Text("\(i + 1)").font(.caption.weight(.heavy)).foregroundStyle(Theme.muted).frame(width: 18)
                    MerchantAvatar(name: m.name)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(m.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(T("\(m.count) مرة · متوسط \(Fmt.money(m.total / Double(max(1, m.count)), decimals: 0))",
                               "\(m.count)× · avg \(Fmt.money(m.total / Double(max(1, m.count)), decimals: 0))"))
                            .font(.caption).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Money(value: m.total, font: .subheadline.weight(.bold), decimals: 0)
                }
            }
        }
    }

    // MARK: Records

    func records(from: Date, to: Date) -> some View {
        let r = Engine.records(store.transactions, from: from, to: to)
        return CardBox {
            Text(T("أرقامك القياسية", "Your records")).font(.headline)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                record("flame.fill", Theme.spend, T("أكثر يوم صرف", "Biggest day"),
                       r.topDay.map { store.settings.hideAmounts ? "••••" : Fmt.money($0.total, decimals: 0) } ?? "—",
                       r.topDay.map { Fmt.date($0.day, "EEEEdMMM") })
                record("bag.fill", Color(hex: "#EC4899"), T("أكبر عملية", "Largest purchase"),
                       r.biggest.map { store.settings.hideAmounts ? "••••" : Fmt.money($0.amount, decimals: 0) } ?? "—", r.biggest?.title)
                record("leaf.fill", Theme.income, T("أطول فترة بلا صرف", "Longest no-spend run"), Fmt.days(r.longestNoSpendStreak),
                       T("\(r.noSpendDays) يوم بلا صرف", "\(r.noSpendDays) no-spend days"))
                record("heart.fill", Theme.commit, T("تاجرك المفضل", "Favorite place"), r.favorite?.name ?? "—",
                       r.favorite.map { T("\($0.count) زيارة", "\($0.count) visits") })
            }
        }
    }

    func record(_ symbol: String, _ color: Color, _ title: String, _ value: String, _ caption: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol).font(.caption.weight(.semibold)).foregroundStyle(color)
            Text(value).font(Theme.money(18)).lineLimit(1).minimumScaleFactor(0.6)
            if let caption { Text(caption).font(.caption2).foregroundStyle(Theme.muted).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Accounts

    func accountsSplit(from: Date, to: Date) -> some View {
        let spends = store.accounts.map { a in
            (a, store.transactions.filter { $0.accountID == a.id && $0.date >= from && $0.date < to }.reduce(0) { $0 + max(0, $1.spendValue) })
        }.filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }
        let total = spends.reduce(0) { $0 + $1.1 }
        return Group {
            if spends.count > 1 {
                CardBox {
                    Text(T("الصرف حسب الحساب", "Spending by account")).font(.headline)
                    GeometryReader { geo in
                        HStack(spacing: 2) {
                            ForEach(spends, id: \.0.id) { s in
                                Rectangle().fill(Color(hex: Banks.info(s.0.bank).colorHex))
                                    .frame(width: max(4, geo.size.width * s.1 / max(1, total) - 2))
                            }
                        }
                        .clipShape(Capsule())
                    }
                    .frame(height: 12)
                    ForEach(spends, id: \.0.id) { s in
                        HStack {
                            Circle().fill(Color(hex: Banks.info(s.0.bank).colorHex)).frame(width: 10, height: 10)
                            Text(s.0.name).font(.subheadline)
                            Spacer()
                            Money(value: s.1, font: .subheadline.weight(.bold), decimals: 0)
                        }
                    }
                }
            }
        }
    }
}

struct MerchantAvatar: View {
    let name: String
    var size: CGFloat = 34

    var body: some View {
        let palette = ["#0EA5E9", "#F97316", "#10B981", "#8B5CF6", "#EC4899", "#EAB308", "#14B8A6", "#EF4444"]
        let index = abs(name.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }) % palette.count
        Circle().fill(Color(hex: palette[index]).opacity(0.18))
            .frame(width: size, height: size)
            .overlay(Text(String(name.prefix(1)).uppercased()).font(.system(size: size * 0.42, weight: .bold)).foregroundStyle(Color(hex: palette[index])))
    }
}
