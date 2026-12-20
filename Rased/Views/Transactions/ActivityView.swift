import SwiftUI

struct DayGroup: Identifiable {
    let day: Date
    let items: [Transaction]
    var id: Date { day }
    var spent: Double { items.reduce(0) { $0 + $1.spendValue } }
}

enum FlowFilter: String, CaseIterable, Identifiable {
    case all, spending, income
    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: return T("الكل", "All")
        case .spending: return T("مصروف", "Spending")
        case .income: return T("دخل", "Income")
        }
    }
}

struct ActivityView: View {
    @Environment(Store.self) private var store
    @Environment(AppState.self) private var app
    @State private var search = ""
    @State private var flow: FlowFilter = .all
    @State private var calendarMode = Screenshot.current == "calendar"
    @State private var selected: Transaction?
    @State private var month = Date()
    @State private var pickedDay: Date?
    @State private var accountFilter: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    filters
                    summary
                }
                .listRowBackground(Theme.card)

                if calendarMode {
                    Section {
                        MonthHeatmap(month: $month, picked: $pickedDay)
                    }
                    .listRowBackground(Theme.card)
                }

                let groups = grouped
                if groups.isEmpty {
                    Section {
                        EmptyState(symbol: "magnifyingglass", title: T("ما فيه عمليات", "Nothing here"),
                                   subtitle: T("غيّر الفلتر أو الفترة.", "Try another filter or period."))
                    }
                    .listRowBackground(Theme.card)
                }
                ForEach(groups) { group in
                    Section {
                        ForEach(group.items) { tx in
                            Button { selected = tx } label: { TxRow(tx: tx) }
                                .buttonStyle(.plain)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) { store.delete(tx.id) } label: {
                                        Label(T("حذف", "Delete"), systemImage: "trash")
                                    }
                                    Button {
                                        var t = tx
                                        t.excluded.toggle()
                                        store.update(t)
                                    } label: {
                                        Label(tx.excluded ? T("احسبها", "Include") : T("استبعد", "Exclude"),
                                              systemImage: tx.excluded ? "eye" : "eye.slash")
                                    }
                                    .tint(Theme.muted)
                                }
                        }
                    } header: {
                        HStack {
                            Text(Fmt.dayTitle(group.day)).font(.subheadline.weight(.bold)).foregroundStyle(.primary)
                            Spacer()
                            if group.spent > 0 {
                                Money(value: -group.spent, font: .subheadline.weight(.semibold), color: Theme.muted, decimals: 0)
                            }
                        }
                        .textCase(nil)
                    }
                    .listRowBackground(Theme.card)
                }
                Color.clear.frame(height: 70).listRowBackground(Color.clear)
            }
            .listStyle(.insetGrouped)
            .screenBackground()
            .searchable(text: $search, prompt: T("ابحث بالتاجر أو المبلغ أو الملاحظة", "Search merchant, amount or note"))
            .navigationTitle(T("العمليات", "Activity"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { withAnimation { calendarMode.toggle(); pickedDay = nil } } label: {
                        Image(systemName: calendarMode ? "list.bullet" : "calendar")
                    }
                }
            }
            .overlay(alignment: .bottomTrailing) { AddButton() }
            .sheet(item: $selected) { TransactionDetailView(tx: $0) }
            .onAppear {
                if Screenshot.current == "calendar" { pickedDay = Calendar.current.date(byAdding: .day, value: -2, to: Date()) }
            }
        }
    }

    // MARK: Filters

    var filters: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("", selection: $flow) {
                ForEach(FlowFilter.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if !calendarMode {
                        Menu {
                            ForEach(ActivityPeriod.allCases) { p in
                                Button(p.title) { app.activityPeriod = p }
                            }
                        } label: { Pill(text: app.activityPeriod.title, symbol: "calendar", color: Theme.brand, filled: true) }
                    }
                    Menu {
                        Button(T("كل الأقسام", "All categories")) { app.activityCategory = nil }
                        ForEach(store.categories.filter { !$0.hidden }) { c in
                            Button(Lang.isArabic ? c.nameAR : c.nameEN) { app.activityCategory = c.id }
                        }
                    } label: {
                        Pill(text: app.activityCategory.map { Lang.isArabic ? store.category($0).nameAR : store.category($0).nameEN } ?? T("كل الأقسام", "All categories"),
                             symbol: "square.grid.2x2", color: app.activityCategory == nil ? Theme.muted : Theme.brand, filled: app.activityCategory != nil)
                    }
                    if store.accounts.count > 1 {
                        Menu {
                            Button(T("كل الحسابات", "All accounts")) { accountFilter = nil }
                            ForEach(store.accounts) { a in Button(a.name) { accountFilter = a.id } }
                        } label: {
                            Pill(text: store.account(accountFilter)?.name ?? T("كل الحسابات", "All accounts"), symbol: "building.columns",
                                 color: accountFilter == nil ? Theme.muted : Theme.brand, filled: accountFilter != nil)
                        }
                    }
                    if app.activityCategory != nil || accountFilter != nil || flow != .all {
                        Button {
                            app.activityCategory = nil
                            accountFilter = nil
                            flow = .all
                        } label: { Pill(text: T("مسح", "Clear"), symbol: "xmark", color: Theme.spend) }
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    var summary: some View {
        let items = filtered
        let spent = items.reduce(0) { $0 + $1.spendValue }
        let income = items.filter(\.isIncome).reduce(0) { $0 + $1.amount }
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(T("مصروف", "Spent")).font(.caption).foregroundStyle(Theme.muted)
                Money(value: spent, font: Theme.money(19), decimals: 0)
            }
            Spacer()
            VStack(alignment: .leading, spacing: 2) {
                Text(T("دخل", "Income")).font(.caption).foregroundStyle(Theme.muted)
                Money(value: income, font: Theme.money(19), color: Theme.income, decimals: 0)
            }
            Spacer()
            VStack(alignment: .leading, spacing: 2) {
                Text(T("عدد العمليات", "Count")).font(.caption).foregroundStyle(Theme.muted)
                Text("\(items.count)").font(Theme.money(19))
            }
        }
    }

    // MARK: Data

    var range: (Date, Date) {
        let cal = Engine.calendar
        if calendarMode {
            let start = cal.date(from: cal.dateComponents([.year, .month], from: month)) ?? month
            if let d = pickedDay {
                let s = cal.startOfDay(for: d)
                return (s, cal.date(byAdding: .day, value: 1, to: s)!)
            }
            return (start, cal.date(byAdding: .month, value: 1, to: start)!)
        }
        let info = store.cycleInfo()
        switch app.activityPeriod {
        case .cycle: return (info.start, info.end)
        case .lastCycle:
            let prev = Engine.cycle(for: cal.date(byAdding: .day, value: -1, to: info.start)!, payday: store.settings.payday,
                                    salaries: store.transactions.filter { $0.categoryID == Cat.salary }.map(\.date))
            return (prev.start, info.start)
        case .month: return (cal.date(byAdding: .day, value: -30, to: Date())!, Date().addingTimeInterval(86400))
        case .all: return (.distantPast, .distantFuture)
        }
    }

    var filtered: [Transaction] {
        let bounds = range
        let from = bounds.0, to = bounds.1
        let q = SMSParser.fold(search.trimmed)
        return store.transactions.filter { t in
            guard t.date >= from && t.date < to else { return false }
            if let c = app.activityCategory, t.categoryID != c { return false }
            if let a = accountFilter, t.accountID != a { return false }
            switch flow {
            case .all: break
            case .spending: if t.flow != .expense { return false }
            case .income: if !(t.flow == .income || t.flow == .refund) { return false }
            }
            if !q.isEmpty {
                let cat = store.category(t.categoryID)
                let hay = SMSParser.fold("\(t.title) \(t.rawMerchant ?? "") \(t.note ?? "") \(cat.nameAR) \(cat.nameEN) \(Fmt.number(t.amount)) \(t.amount)")
                if !hay.contains(q) { return false }
            }
            return true
        }
    }

    var grouped: [DayGroup] {
        let cal = Calendar.current
        let dict = Dictionary(grouping: filtered) { cal.startOfDay(for: $0.date) }
        return dict.map { DayGroup(day: $0.key, items: $0.value.sorted { $0.date > $1.date }) }.sorted { $0.day > $1.day }
    }
}

// MARK: - Calendar heatmap

struct MonthHeatmap: View {
    @Environment(Store.self) private var store
    @Binding var month: Date
    @Binding var picked: Date?

    var body: some View {
        let cal = Engine.calendar
        let start = cal.date(from: cal.dateComponents([.year, .month], from: month)) ?? month
        let days = cal.range(of: .day, in: .month, for: start)?.count ?? 30
        let end = cal.date(byAdding: .month, value: 1, to: start)!
        let totals = Dictionary(Engine.dailyTotals(store.transactions, from: start, to: end).map { ($0.day, $0.total) }, uniquingKeysWith: +)
        let maxValue = max(1, totals.values.max() ?? 1)
        let offset = (cal.component(.weekday, from: start) - 1) % 7
        let monthTotal = totals.values.reduce(0, +)

        VStack(spacing: 12) {
            HStack {
                Button { month = cal.date(byAdding: .month, value: -1, to: month)!; picked = nil } label: { Image(systemName: "chevron.backward") }
                Spacer()
                VStack(spacing: 2) {
                    Text(Fmt.monthYear(start)).font(.headline)
                    Money(value: monthTotal, font: .caption.weight(.semibold), color: Theme.muted, decimals: 0)
                }
                Spacer()
                Button { month = cal.date(byAdding: .month, value: 1, to: month)!; picked = nil } label: { Image(systemName: "chevron.forward") }
            }
            .buttonStyle(.borderless)
            .font(.headline)

            let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
            let cells: [HeatCell] = (1...7).map { HeatCell(id: "w\($0)", kind: .weekday($0)) }
                + (0..<offset).map { HeatCell(id: "p\($0)", kind: .pad) }
                + (1...days).map { HeatCell(id: "d\($0)", kind: .day($0)) }
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(cells) { cell in
                    switch cell.kind {
                    case .weekday(let w):
                        Text(Fmt.shortWeekdayName(w)).font(.caption2.weight(.semibold)).foregroundStyle(Theme.muted)
                    case .pad:
                        Color.clear.frame(height: 40)
                    case .day(let d):
                        dayCell(d, start: start, totals: totals, maxValue: maxValue)
                    }
                }
            }
            .environment(\.layoutDirection, Lang.isArabic ? .rightToLeft : .leftToRight)

            HStack(spacing: 6) {
                Text(T("أقل", "Less")).font(.caption2).foregroundStyle(Theme.muted)
                ForEach([0.1, 0.3, 0.55, 0.8, 1.0], id: \.self) { v in
                    RoundedRectangle(cornerRadius: 3).fill(heat(v, empty: false)).frame(width: 16, height: 10)
                }
                Text(T("أكثر", "More")).font(.caption2).foregroundStyle(Theme.muted)
                Spacer()
                Text(picked.map { Fmt.date($0, "EEEEdMMMM") } ?? T("اضغط يوم لعرض عملياته", "Tap a day to see it"))
                    .font(.caption2.weight(.semibold)).foregroundStyle(Theme.muted)
            }
        }
        .padding(.vertical, 6)
    }

    func dayCell(_ d: Int, start: Date, totals: [Date: Double], maxValue: Double) -> some View {
        let cal = Engine.calendar
        let date = cal.date(byAdding: .day, value: d - 1, to: start) ?? start
        let total = totals[date] ?? 0
        let isPicked = picked.map { cal.isDate($0, inSameDayAs: date) } ?? false
        let future = date > Date()
        return Button {
            picked = isPicked ? nil : date
        } label: {
            VStack(spacing: 1) {
                Text("\(d)").font(.caption.weight(.bold))
                if total > 0 && !store.settings.hideAmounts {
                    Text(Fmt.compact(total)).font(.system(size: 8, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .foregroundStyle(total / maxValue > 0.55 ? Color.white : (future ? Theme.muted : Color.primary))
            .background(heat(total / maxValue, empty: total == 0 && !future), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(isPicked ? Theme.brand : .clear, lineWidth: 2))
            .overlay(alignment: .topTrailing) {
                if cal.isDateInToday(date) { Circle().fill(Theme.brand).frame(width: 6, height: 6).padding(4) }
            }
        }
        .buttonStyle(.plain)
    }

    func heat(_ v: Double, empty: Bool) -> Color {
        if empty { return Theme.income.opacity(0.10) }
        if v <= 0 { return Theme.card2 }
        let stops: [(Double, String)] = [(0.15, "#FDE68A"), (0.35, "#FDBA74"), (0.55, "#FB923C"), (0.8, "#EF4444"), (1.01, "#B91C1C")]
        for (limit, hex) in stops where v <= limit { return Color(hex: hex) }
        return Color(hex: "#B91C1C")
    }
}

struct HeatCell: Identifiable {
    enum Kind { case weekday(Int), pad, day(Int) }
    let id: String
    let kind: Kind
}
