import SwiftUI
import Charts

struct HomeView: View {
    @Environment(Store.self) private var store
    @Environment(AppState.self) private var app
    @State private var selected: Transaction?
    @State private var showInbox = false

    var body: some View {
        let info = store.cycleInfo(now: app.now)
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 16) {
                        header
                        if !store.inbox.isEmpty { inboxBanner }
                        HeroCard(info: info)
                        QuickStats(info: info)
                        PaceCard(info: info)
                        UpcomingCard(info: info)
                        AccountsStrip().id("accounts")
                        BudgetsCard(info: info)
                        recentCard
                        InsightList(insights: InsightMaker.make(store, info: info))
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 96)
                }
                .onAppear {
                    if Screenshot.current == "home2" {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { proxy.scrollTo("accounts", anchor: .top) }
                    }
                }
            }
            .screenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .overlay(alignment: .bottomTrailing) { AddButton() }
            .sheet(item: $selected) { TransactionDetailView(tx: $0) }
            .sheet(isPresented: $showInbox) { NavigationStack { InboxView() } }
        }
    }

    var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(greetingLine).font(.title2.weight(.bold)).lineLimit(1).minimumScaleFactor(0.8)
                Text("\(Fmt.date(app.now, "EEEEdMMMM")) · \(Fmt.hijri(app.now))")
                    .font(.subheadline).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer()
            Button {
                store.settings.hideAmounts.toggle()
            } label: {
                Image(systemName: store.settings.hideAmounts ? "eye.slash.fill" : "eye.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 42, height: 42)
                    .background(Theme.card, in: Circle())
                    .overlay(Circle().stroke(Theme.stroke))
            }
            .foregroundStyle(.primary)
            .accessibilityLabel(T("إخفاء المبالغ", "Hide amounts"))
        }
        .padding(.horizontal, 4)
    }

    var greetingLine: String {
        let first = store.settings.myName.trimmed.components(separatedBy: " ").first ?? ""
        return first.isEmpty ? Fmt.greeting(app.now) : "\(Fmt.greeting(app.now))، \(first)".replacingOccurrences(of: "،", with: Lang.isArabic ? "،" : ",")
    }

    var inboxBanner: some View {
        Button { showInbox = true } label: {
            HStack(spacing: 12) {
                SymbolBadge(symbol: "envelope.badge.fill", color: Theme.warn, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(T("\(store.inbox.count) رسالة تحتاج مراجعة", "\(store.inbox.count) messages to review")).font(.subheadline.weight(.bold))
                    Text(T("ما قدرت أقرأها تلقائياً، أضفها بضغطة.", "I couldn't read them automatically; add them in a tap."))
                        .font(.caption).foregroundStyle(Theme.muted)
                }
                Spacer()
                Image(systemName: "chevron.forward").font(.caption.weight(.bold)).foregroundStyle(Theme.muted)
            }
            .padding(14)
            .background(Theme.warn.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    var recentCard: some View {
        VStack(spacing: 10) {
            SectionTitle(title: T("آخر العمليات", "Recent"), action: T("الكل", "All")) { app.tab = .activity }
            CardBox(padding: 12) {
                let recent = Array(store.transactions.prefix(6))
                if recent.isEmpty {
                    EmptyState(symbol: "tray", title: T("لا توجد عمليات بعد", "No transactions yet"),
                               subtitle: T("فعّل أتمتة الرسائل من الإعدادات، أو أضف عملية يدوياً.", "Turn on the SMS automation in Settings, or add one manually."))
                } else {
                    ForEach(Array(recent.enumerated()), id: \.element.id) { i, tx in
                        Button { selected = tx } label: { TxRow(tx: tx, showDate: !Calendar.current.isDateInToday(tx.date)) }
                            .buttonStyle(.plain)
                        if i < recent.count - 1 { Divider().padding(.leading, 54) }
                    }
                }
            }
        }
    }
}

// MARK: - Add button

struct AddButton: View {
    @Environment(AppState.self) private var app

    var body: some View {
        Button {
            app.addIncome = false
            app.showAdd = true
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .background(LinearGradient(colors: [Color(hex: "#0B7A5C"), Color(hex: "#12B489")], startPoint: .top, endPoint: .bottom), in: Circle())
                .shadow(color: Color(hex: "#0B7A5C").opacity(0.4), radius: 12, y: 6)
        }
        .padding(.trailing, 18)
        .padding(.bottom, 16)
        .accessibilityLabel(T("إضافة عملية", "Add transaction"))
    }
}

// MARK: - Hero

struct HeroCard: View {
    @Environment(Store.self) private var store
    let info: CycleInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(info.leftToday >= 0 ? T("متاح لك اليوم", "Safe to spend today") : T("تجاوزت حد اليوم بـ", "Over today's limit by"))
                        .font(.subheadline.weight(.semibold))
                        .opacity(0.9)
                    BigMoney(value: abs(info.leftToday), size: 46, color: .white)
                    HStack(spacing: 4) {
                        Text(T("ميزانية اليوم", "Today's budget"))
                        Money(value: info.allowanceToday, font: .footnote.weight(.semibold), color: .white, decimals: 0)
                    }
                    .font(.footnote)
                    .opacity(0.85)
                }
                Spacer(minLength: 0)
                ZStack {
                    Ring(progress: info.todayProgress, lineWidth: 11, colors: Theme.ringColors, track: .white.opacity(0.18))
                    VStack(spacing: 0) {
                        Text(Fmt.percent(info.todayProgress)).font(Theme.money(20))
                        Text(T("متبقي", "left")).font(.caption2.weight(.semibold)).opacity(0.85)
                    }
                }
                .frame(width: 94, height: 94)
            }

            paceChip

            HStack(alignment: .top, spacing: 0) {
                mini(T("صرفت اليوم", "Spent today"), value: info.spentToday)
                divider
                mini(T("باقي الدورة", "Left this cycle"), value: info.remaining)
                divider
                VStack(alignment: .leading, spacing: 3) {
                    Text(T("الراتب بعد", "Payday in")).font(.caption.weight(.medium)).opacity(0.8)
                    Text(Fmt.days(info.daysToPayday)).font(Theme.money(17)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .padding(20)
        .foregroundStyle(.white)
        .background(
            ZStack {
                LinearGradient(colors: Theme.heroColors, startPoint: .bottomLeading, endPoint: .topTrailing)
                Circle().fill(.white.opacity(0.07)).frame(width: 220).offset(x: 140, y: -110)
                Circle().fill(.white.opacity(0.05)).frame(width: 160).offset(x: -150, y: 120)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        )
        .shadow(color: Color(hex: "#063F33").opacity(0.25), radius: 16, y: 8)
    }

    var divider: some View {
        Rectangle().fill(.white.opacity(0.2)).frame(width: 1, height: 34).padding(.horizontal, 10)
    }

    func mini(_ title: String, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption.weight(.medium)).opacity(0.8).lineLimit(1)
            Money(value: value, font: Theme.money(17), color: .white, decimals: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    var paceChip: some View {
        let ahead = info.pace
        let good = ahead <= 0
        return HStack(spacing: 6) {
            Image(systemName: good ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
            if store.settings.hideAmounts {
                Text(good ? T("ضمن خطتك", "On plan") : T("أسرع من خطتك", "Ahead of plan"))
            } else {
                Text(good
                     ? T("أقل من خطتك بـ \(Fmt.money(-ahead, decimals: 0))", "\(Fmt.money(-ahead, decimals: 0)) under plan")
                     : T("أسرع من خطتك بـ \(Fmt.money(ahead, decimals: 0))", "\(Fmt.money(ahead, decimals: 0)) ahead of plan"))
            }
            Spacer()
            Text(T("يوم \(info.dayIndex) من \(info.daysTotal)", "Day \(info.dayIndex) of \(info.daysTotal)")).opacity(0.85)
        }
        .font(.footnote.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background((good ? Color.white.opacity(0.14) : Color(hex: "#FFB020").opacity(0.3)), in: Capsule())
    }
}

// MARK: - Quick stats

struct QuickStats: View {
    @Environment(Store.self) private var store
    let info: CycleInfo

    var body: some View {
        let rec = Engine.records(store.transactions, from: info.start, to: info.end)
        let net = info.income - info.spent - info.commitmentsPaid
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            StatTile(symbol: "creditcard.fill", title: T("مصروف الدورة", "Spent this cycle"), value: info.spent,
                     caption: T("من \(Fmt.money(info.budget, decimals: 0)) · بدون الالتزامات", "of \(Fmt.money(info.budget, decimals: 0)) · excl. bills"),
                     tint: info.progress > 1 ? Theme.spend : Theme.brand, progress: info.progress)
            StatTile(symbol: "arrow.down.left.circle.fill", title: T("دخل الدورة", "Income this cycle"), value: info.income,
                     caption: store.settings.hideAmounts ? nil : T("الصافي \(Fmt.money(net, decimals: 0, sign: true))", "Net \(Fmt.money(net, decimals: 0, sign: true))"),
                     tint: Theme.income)
            StatTile(symbol: "flame.fill", title: T("أكثر يوم صرف", "Biggest day"), value: rec.topDay?.total ?? 0,
                     caption: rec.topDay.map { Fmt.date($0.day, "EEEEdMMM") } ?? T("لا يوجد بعد", "None yet"), tint: Theme.spend)
            StatTile(symbol: "divide.circle.fill", title: T("متوسطك اليومي", "Daily average"), value: rec.averagePerDay,
                     caption: T("هدفك \(Fmt.money(info.budget / Double(max(1, info.daysTotal)), decimals: 0)) باليوم", "Target \(Fmt.money(info.budget / Double(max(1, info.daysTotal)), decimals: 0)) a day"),
                     tint: Theme.commit)
            StatTile(symbol: "bag.fill", title: T("أكبر عملية", "Largest purchase"), value: rec.biggest?.amount ?? 0,
                     caption: rec.biggest?.title ?? T("لا يوجد بعد", "None yet"), tint: Color(hex: "#EC4899"))
            StatTile(symbol: "leaf.fill", title: T("أيام بلا صرف", "No-spend days"), value: nil,
                     text: "\(rec.noSpendDays)",
                     caption: rec.currentNoSpendStreak > 0 ? T("سلسلتك الحالية \(Fmt.days(rec.currentNoSpendStreak))", "Current streak: \(rec.currentNoSpendStreak) days")
                        : (rec.longestNoSpendStreak > 0 ? T("أطول سلسلة \(Fmt.days(rec.longestNoSpendStreak))", "Longest streak: \(rec.longestNoSpendStreak) days")
                                                        : T("جرّب يوم بدون صرف", "Try a no-spend day")),
                     tint: Theme.income)
        }
    }
}

// MARK: - Pace chart

struct PaceCard: View {
    @Environment(Store.self) private var store
    let info: CycleInfo

    struct Point: Identifiable {
        let id = UUID()
        let day: Int
        let value: Double
        let series: String
    }

    var body: some View {
        let points = makePoints()
        CardBox {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(T("مسار صرفك", "Spending pace")).font(.headline)
                    Text(T("مقارنة بالدورة الماضية وبخطتك", "vs last cycle and your plan")).font(.caption).foregroundStyle(Theme.muted)
                }
                Spacer()
                Money(value: info.spent, font: Theme.money(18), decimals: 0)
            }
            Chart(points) { p in
                LineMark(x: .value("Day", p.day), y: .value("SAR", p.value), series: .value("Series", p.series))
                    .foregroundStyle(color(p.series))
                    .lineStyle(StrokeStyle(lineWidth: p.series == "now" ? 3 : 1.6, lineCap: .round, dash: p.series == "now" ? [] : [4, 4]))
                    .interpolationMethod(.monotone)
            }
            .chartXScale(domain: 1...max(2, info.daysTotal))
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { v in
                    AxisGridLine().foregroundStyle(Theme.stroke)
                    AxisValueLabel { if let d = v.as(Double.self) { Text(Fmt.compact(d)).font(.caption2) } }
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                    AxisValueLabel().font(.caption2)
                }
            }
            .frame(height: 170)
            .environment(\.layoutDirection, .leftToRight)
            HStack(spacing: 14) {
                legend(T("هذه الدورة", "This cycle"), color("now"), dashed: false)
                legend(T("الدورة الماضية", "Last cycle"), color("last"), dashed: true)
                legend(T("الخطة", "Plan"), color("plan"), dashed: true)
            }
            .font(.caption)
        }
    }

    func color(_ s: String) -> Color {
        switch s {
        case "now": return Theme.brand
        case "last": return Theme.muted
        default: return Theme.warn
        }
    }

    func legend(_ title: String, _ color: Color, dashed: Bool) -> some View {
        HStack(spacing: 5) {
            Capsule().fill(color).frame(width: 14, height: dashed ? 2 : 4)
            Text(title).foregroundStyle(Theme.muted)
        }
    }

    func makePoints() -> [Point] {
        let cal = Engine.calendar
        var out: [Point] = []
        let now = Engine.cumulative(store.transactions.filter { $0.commitmentID == nil }, from: info.start, to: info.end)
        for (i, v) in now.enumerated() { out.append(Point(day: i + 1, value: v, series: "now")) }
        let prevStart = cal.date(byAdding: .month, value: -1, to: info.start) ?? info.start
        let last = Engine.cumulative(store.transactions.filter { $0.commitmentID == nil }, from: prevStart, to: info.start)
        for (i, v) in last.enumerated() where i < info.daysTotal { out.append(Point(day: i + 1, value: v, series: "last")) }
        out.append(Point(day: 1, value: info.budget / Double(info.daysTotal), series: "plan"))
        out.append(Point(day: info.daysTotal, value: info.budget, series: "plan"))
        return out
    }
}

// MARK: - Upcoming commitments

struct UpcomingCard: View {
    @Environment(Store.self) private var store
    @Environment(AppState.self) private var app
    let info: CycleInfo

    var body: some View {
        VStack(spacing: 10) {
            SectionTitle(title: T("التزامات قادمة", "Upcoming bills"),
                         subtitle: store.settings.hideAmounts ? nil : T("باقي هذه الدورة \(Fmt.money(info.dueTotal, decimals: 0))", "Still due this cycle: \(Fmt.money(info.dueTotal, decimals: 0))"),
                         action: T("الكل", "All")) { app.tab = .plan }
            let items = upcoming
            if items.isEmpty {
                CardBox {
                    HStack(spacing: 12) {
                        SymbolBadge(symbol: "calendar.badge.plus", color: Theme.commit)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(T("أضف التزاماتك", "Add your commitments")).font(.subheadline.weight(.bold))
                            Text(T("إيجار، اشتراكات، أقساط تابي وتمارا… عشان تنحجز من ميزانيتك قبل لا تصرفها.",
                                   "Rent, subscriptions, Tabby/Tamara installments… reserved before you spend."))
                                .font(.caption).foregroundStyle(Theme.muted)
                        }
                    }
                }
                .onTapGesture { app.tab = .plan }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(items) { item in DueCard(item: item) }
                    }
                    .padding(.horizontal, 1)
                }
            }
        }
    }

    var upcoming: [DueItem] {
        let soon = Engine.dueItems(commitments: store.commitments, from: Date(), to: Date().addingTimeInterval(86400 * 35))
        var seen = Set<UUID>()
        return soon.filter { seen.insert($0.commitment.id).inserted }.prefix(8).map { $0 }
    }
}

struct DueCard: View {
    @Environment(Store.self) private var store
    let item: DueItem

    var body: some View {
        let c = item.commitment
        let days = Engine.days(from: Date(), to: item.date)
        let cat = store.category(c.categoryID)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                CategoryIcon(category: cat, size: 34)
                Spacer()
                Pill(text: days < 0 ? T("متأخر", "Overdue") : Fmt.inDays(days),
                     color: days < 0 ? Theme.spend : (days <= 2 ? Theme.warn : Theme.muted))
            }
            Text(c.name).font(.subheadline.weight(.bold)).lineLimit(1)
            Money(value: c.amount, font: Theme.money(18), decimals: 0)
            if let total = c.installmentsTotal {
                VStack(alignment: .leading, spacing: 4) {
                    Bar(value: Double(c.installmentsPaid) / Double(max(1, total)), color: Theme.commit, height: 5)
                    Text(T("قسط \(c.installmentsPaid + 1) من \(total)", "Payment \(c.installmentsPaid + 1) of \(total)"))
                        .font(.caption2).foregroundStyle(Theme.muted)
                }
            } else {
                Text(Fmt.shortDate(item.date)).font(.caption).foregroundStyle(Theme.muted)
            }
        }
        .padding(14)
        .frame(width: 158, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.stroke))
    }
}

// MARK: - Accounts

struct AccountsStrip: View {
    @Environment(Store.self) private var store

    var body: some View {
        let accounts = store.accounts.filter { !$0.hidden }
        if !accounts.isEmpty {
            VStack(spacing: 10) {
                SectionTitle(title: T("حساباتك", "Your accounts"),
                             subtitle: store.totalBalance.map { store.settings.hideAmounts ? T("إجمالي الأرصدة ••••", "Total ••••") : T("إجمالي الأرصدة المعروفة \(Fmt.money($0, decimals: 0))", "Known balances \(Fmt.money($0, decimals: 0))") })
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(accounts) { AccountCard(account: $0) }
                    }
                    .padding(.horizontal, 1)
                }
            }
        }
    }
}

struct AccountCard: View {
    @Environment(Store.self) private var store
    let account: Account

    var body: some View {
        let info = Banks.info(account.bank)
        let color = Color(hex: info.colorHex)
        let cycle = store.cycleInfo()
        let spent = store.transactions.filter { $0.accountID == account.id && $0.date >= cycle.start }.reduce(0) { $0 + max(0, $1.spendValue) }
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle().fill(color).frame(width: 26, height: 26)
                    .overlay(Text(String((Lang.isArabic ? info.nameAR : info.nameEN).prefix(1))).font(.caption.weight(.heavy)).foregroundStyle(.white))
                VStack(alignment: .leading, spacing: 0) {
                    Text(account.name.contains("••") ? (Lang.isArabic ? info.nameAR : info.nameEN) : account.name)
                        .font(.subheadline.weight(.bold)).lineLimit(1).minimumScaleFactor(0.75)
                    Text(account.last4.map { "••\($0) · \(typeName)" } ?? typeName)
                        .font(.caption2).foregroundStyle(Theme.muted).lineLimit(1)
                }
            }
            if let balance = account.balance {
                Money(value: balance, font: Theme.money(19), decimals: 0)
                Text(T("الرصيد · \(Fmt.dayTitle(account.balanceDate ?? Date()))", "Balance · \(Fmt.dayTitle(account.balanceDate ?? Date()))"))
                    .font(.caption2).foregroundStyle(Theme.muted).lineLimit(1)
            } else {
                Money(value: -spent, font: Theme.money(19), decimals: 0)
                Text(T("صرف هذه الدورة", "Spent this cycle")).font(.caption2).foregroundStyle(Theme.muted)
            }
        }
        .padding(14)
        .frame(width: 168, alignment: .leading)
        .background(
            ZStack(alignment: .topTrailing) {
                Theme.card
                Circle().fill(color.opacity(0.12)).frame(width: 90).offset(x: 30, y: -40)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.stroke))
    }

    var typeName: String {
        switch account.type {
        case .debit: return T("مدى", "Debit")
        case .credit: return T("بطاقة ائتمانية", "Credit card")
        case .wallet: return T("محفظة", "Wallet")
        case .cash: return T("كاش", "Cash")
        }
    }
}

// MARK: - Category budgets

struct BudgetRow: Identifiable {
    let cat: Category
    let spent: Double
    let limit: Double?
    var id: String { cat.id }
}

struct BudgetsCard: View {
    @Environment(Store.self) private var store
    @Environment(AppState.self) private var app
    let info: CycleInfo

    var body: some View {
        let totals = Engine.byCategory(store.transactions, from: info.start, to: info.end)
        let budgeted = store.spendingCategories.filter { ($0.budget ?? 0) > 0 }
        let rows: [BudgetRow] = budgeted.isEmpty
            ? totals.prefix(5).map { BudgetRow(cat: store.category($0.key), spent: $0.total, limit: nil) }
            : budgeted.map { c in BudgetRow(cat: c, spent: totals.first { $0.key == c.id }?.total ?? 0, limit: c.budget) }
                .sorted { ($0.spent / max(1, $0.limit ?? 1)) > ($1.spent / max(1, $1.limit ?? 1)) }
        if !rows.isEmpty {
            VStack(spacing: 10) {
                SectionTitle(title: budgeted.isEmpty ? T("وين راحت فلوسك", "Where your money went") : T("ميزانيات الأقسام", "Category budgets"),
                             action: T("التفاصيل", "Details")) { app.tab = .insights }
                CardBox {
                    let maxTotal = rows.map(\.spent).max() ?? 1
                    ForEach(rows) { row in
                        BudgetRowView(row: row, maxTotal: maxTotal, marker: Double(info.dayIndex) / Double(info.daysTotal))
                    }
                }
            }
        }
    }
}

struct BudgetRowView: View {
    @Environment(Store.self) private var store
    let row: BudgetRow
    let maxTotal: Double
    let marker: Double

    var body: some View {
        HStack(spacing: 12) {
            CategoryIcon(category: row.cat, size: 34)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(Lang.isArabic ? row.cat.nameAR : row.cat.nameEN).font(.subheadline.weight(.semibold))
                    Spacer()
                    Money(value: row.spent, font: .subheadline.weight(.bold), decimals: 0)
                    if let limit = row.limit {
                        Text("/ \(store.settings.hideAmounts ? "••" : Fmt.number(limit, decimals: 0))")
                            .font(.caption).foregroundStyle(Theme.muted)
                    }
                }
                Bar(value: row.limit.map { row.spent / max(1, $0) } ?? row.spent / max(1, maxTotal),
                    color: Color(hex: row.cat.colorHex), height: 7,
                    marker: row.limit != nil ? marker : nil)
            }
        }
    }
}

// MARK: - Insights list

struct InsightList: View {
    let insights: [Insight]

    var body: some View {
        if !insights.isEmpty {
            VStack(spacing: 10) {
                SectionTitle(title: T("ملاحظات راصد", "Rased noticed"))
                VStack(spacing: 10) {
                    ForEach(insights) { i in
                        HStack(alignment: .top, spacing: 12) {
                            SymbolBadge(symbol: i.symbol, color: Color(hex: i.colorHex), size: 34)
                            Text(i.text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.stroke))
                    }
                }
            }
        }
    }
}
