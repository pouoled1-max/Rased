import SwiftUI

struct PlanView: View {
    @Environment(Store.self) private var store
    @Environment(AppState.self) private var app
    @State private var path: [PlanRoute] = []
    @State private var showBudget = false

    enum PlanRoute: Hashable { case commitments, goals, debts, budgets, afford }

    var body: some View {
        let info = store.cycleInfo(now: app.now)
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 16) {
                    budgetCard(info)
                    commitmentsCard(info)
                    goalsCard
                    HStack(spacing: 12) {
                        debtsTile
                        affordTile
                    }
                    budgetsTile
                }
                .padding(16)
                .padding(.bottom, 40)
            }
            .screenBackground()
            .navigationTitle(T("التخطيط", "Plan"))
            .navigationDestination(for: PlanRoute.self) { route in
                switch route {
                case .commitments: CommitmentsView()
                case .goals: GoalsView()
                case .debts: DebtsView()
                case .budgets: CategoryBudgetsView()
                case .afford: AffordView()
                }
            }
            .sheet(isPresented: $showBudget) { BudgetEditor() }
            .onAppear {
                switch Screenshot.current {
                case "commitments": path = [.commitments]
                case "goals": path = [.goals]
                case "debts": path = [.debts]
                case "afford": path = [.afford]
                case "budgets": path = [.budgets]
                default: break
                }
            }
        }
    }

    // MARK: Budget

    func budgetCard(_ info: CycleInfo) -> some View {
        CardBox {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(T("ميزانية الصرف للدورة", "Spending budget per cycle")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.muted)
                    BigMoney(value: store.settings.monthlyBudget, size: 34)
                    Text(T("من يوم \(store.settings.payday) لكل شهر · \(Fmt.date(info.start, "dMMM")) – \(Fmt.date(info.end.addingTimeInterval(-1), "dMMM"))",
                           "From day \(store.settings.payday) monthly · \(Fmt.date(info.start, "dMMM")) – \(Fmt.date(info.end.addingTimeInterval(-1), "dMMM"))"))
                        .font(.caption).foregroundStyle(Theme.muted)
                }
                Spacer()
                Button(T("تعديل", "Edit")) { showBudget = true }
                    .buttonStyle(.bordered)
                    .tint(Theme.brand)
            }
            Bar(value: info.progress, color: Theme.brand, height: 10, marker: Double(info.dayIndex) / Double(info.daysTotal))
            HStack {
                Text(T("صرفت \(Fmt.money(info.spent, decimals: 0))", "Spent \(Fmt.money(info.spent, decimals: 0))"))
                Spacer()
                Text(T("باقي \(Fmt.money(info.remaining, decimals: 0))", "Left \(Fmt.money(info.remaining, decimals: 0))"))
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.muted)
            .opacity(store.settings.hideAmounts ? 0 : 1)

            if store.settings.expectedIncome > 0 {
                Divider()
                VStack(spacing: 6) {
                    planLine(T("الدخل المتوقع", "Expected income"), store.settings.expectedIncome, color: Theme.income)
                    planLine(T("الالتزامات الشهرية", "Monthly commitments"), -store.monthlyCommitments, color: Theme.commit)
                    planLine(T("الادخار", "Savings"), -max(store.settings.savingsTarget, store.monthlyGoalPlan), color: Theme.warn)
                    Divider()
                    planLine(T("المتاح للصرف", "Free to spend"), store.suggestedBudget ?? 0, color: .primary, bold: true)
                }
                if let s = store.suggestedBudget, abs(s - store.settings.monthlyBudget) > 1 {
                    Button {
                        store.settings.monthlyBudget = s.rounded()
                    } label: {
                        Label(T("استخدم \(Fmt.money(s, decimals: 0)) كميزانية", "Use \(Fmt.money(s, decimals: 0)) as budget"), systemImage: "wand.and.stars")
                            .font(.subheadline.weight(.semibold))
                    }
                    .tint(Theme.brand)
                }
            }
        }
    }

    func planLine(_ title: String, _ value: Double, color: Color, bold: Bool = false) -> some View {
        HStack {
            Text(title).font(bold ? .subheadline.weight(.bold) : .subheadline)
            Spacer()
            Money(value: value, font: bold ? .subheadline.weight(.heavy) : .subheadline.weight(.semibold), color: color, sign: !bold, decimals: 0)
        }
    }

    // MARK: Commitments

    func commitmentsCard(_ info: CycleInfo) -> some View {
        let suggestions = Engine.recurringSuggestions(store.transactions, commitments: store.commitments)
        return Button { path.append(.commitments) } label: {
            CardBox {
                HStack {
                    SymbolBadge(symbol: "calendar.badge.clock", color: Theme.commit, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(T("الالتزامات", "Commitments")).font(.headline)
                        Text(T("\(store.commitments.filter(\.active).count) نشط · \(Fmt.money(store.monthlyCommitments, decimals: 0)) شهرياً",
                               "\(store.commitments.filter(\.active).count) active · \(Fmt.money(store.monthlyCommitments, decimals: 0)) a month"))
                            .font(.caption).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    if !suggestions.isEmpty {
                        Pill(text: T("\(suggestions.count) مقترح", "\(suggestions.count) found"), symbol: "sparkles", color: Theme.commit)
                    }
                    Image(systemName: "chevron.forward").font(.caption.weight(.bold)).foregroundStyle(Theme.muted)
                }
                let due = info.due.prefix(4)
                if due.isEmpty {
                    Text(T("ما عليك شي باقي هذه الدورة 👌", "Nothing else due this cycle 👌")).font(.subheadline).foregroundStyle(Theme.muted)
                } else {
                    ForEach(Array(due)) { item in
                        HStack {
                            Text(item.commitment.name).font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(Fmt.inDays(Engine.days(from: Date(), to: item.date))).font(.caption).foregroundStyle(Theme.muted)
                            Money(value: item.amount, font: .subheadline.weight(.bold), decimals: 0)
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Goals

    var goalsCard: some View {
        Button { path.append(.goals) } label: {
            CardBox {
                HStack {
                    SymbolBadge(symbol: "star.circle.fill", color: Theme.warn, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(T("أهداف الادخار", "Savings goals")).font(.headline)
                        Text(T("ادّخر لشي تبيه وتابع تقدمك", "Save for something and track it")).font(.caption).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.forward").font(.caption.weight(.bold)).foregroundStyle(Theme.muted)
                }
                if !store.goals.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            ForEach(store.goals) { g in
                                VStack(spacing: 6) {
                                    ZStack {
                                        Ring(progress: g.saved / max(1, g.target), lineWidth: 7, colors: [Color(hex: g.colorHex), Color(hex: g.colorHex)])
                                        Image(systemName: g.symbol).foregroundStyle(Color(hex: g.colorHex)).font(.title3)
                                    }
                                    .frame(width: 62, height: 62)
                                    Text(g.name).font(.caption.weight(.semibold)).lineLimit(1)
                                    Text(Fmt.percent(g.saved / max(1, g.target))).font(.caption2).foregroundStyle(Theme.muted)
                                }
                                .frame(width: 80)
                            }
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    var debtsTile: some View {
        let lent = store.debts.filter { !$0.settled && $0.direction == .lent }.reduce(0) { $0 + $1.remaining }
        let borrowed = store.debts.filter { !$0.settled && $0.direction == .borrowed }.reduce(0) { $0 + $1.remaining }
        return Button { path.append(.debts) } label: {
            VStack(alignment: .leading, spacing: 8) {
                SymbolBadge(symbol: "person.2.circle.fill", color: Color(hex: "#0EA5E9"))
                Text(T("السلف والديون", "Loans & IOUs")).font(.subheadline.weight(.bold))
                HStack(spacing: 4) {
                    Text(T("لك", "Owed to you")).font(.caption2).foregroundStyle(Theme.muted)
                    Money(value: lent, font: .caption.weight(.bold), color: Theme.income, decimals: 0)
                }
                HStack(spacing: 4) {
                    Text(T("عليك", "You owe")).font(.caption2).foregroundStyle(Theme.muted)
                    Money(value: borrowed, font: .caption.weight(.bold), color: Theme.spend, decimals: 0)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.stroke))
        }
        .buttonStyle(.plain)
    }

    var affordTile: some View {
        Button { path.append(.afford) } label: {
            VStack(alignment: .leading, spacing: 8) {
                SymbolBadge(symbol: "questionmark.circle.fill", color: Color(hex: "#EC4899"))
                Text(T("أقدر أشتريه؟", "Can I afford it?")).font(.subheadline.weight(.bold))
                Text(T("شوف أثر أي مشتريات على ميزانيتك قبل لا تشتري.", "See how a purchase hits your budget before you buy."))
                    .font(.caption).foregroundStyle(Theme.muted)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.stroke))
        }
        .buttonStyle(.plain)
    }

    var budgetsTile: some View {
        Button { path.append(.budgets) } label: {
            CardBox {
                HStack {
                    SymbolBadge(symbol: "chart.bar.doc.horizontal.fill", color: Theme.brand, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(T("ميزانية لكل قسم", "Budgets by category")).font(.headline)
                        Text(T("حط حد للمطاعم أو التوصيل مثلاً، وينبهك راصد قبل لا توصله.", "Cap restaurants or delivery; Rased warns you before you hit it."))
                            .font(.caption).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.forward").font(.caption.weight(.bold)).foregroundStyle(Theme.muted)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Budget editor

struct BudgetEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var budget: Double = 0
    @State private var income: Double = 0
    @State private var savings: Double = 0
    @State private var payday: Int = 27

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    AmountField(title: T("ميزانية الصرف", "Spending budget"), value: $budget)
                } footer: {
                    Text(T("المبلغ اللي تصرفه بحرية كل دورة (أكل، تسوق، بنزين…) بدون الالتزامات الثابتة. راصد يقسمه على الأيام ويعطيك ميزانية كل يوم.",
                           "What you spend freely each cycle (food, shopping, fuel…) excluding fixed commitments. Rased splits it into a daily budget."))
                }
                Section {
                    Picker(T("يوم نزول الراتب", "Payday"), selection: $payday) {
                        ForEach(1...28, id: \.self) { Text("\($0)").tag($0) }
                    }
                } footer: {
                    Text(T("لو نزل الراتب قبل موعده بأيام (مثلاً بسبب الإجازة)، تبدأ الدورة الجديدة من يوم نزوله تلقائياً.",
                           "If salary lands a few days early, the new cycle starts that day automatically."))
                }
                Section(T("للمساعدة في الحساب (اختياري)", "Helps suggest a budget (optional)")) {
                    AmountField(title: T("الدخل الشهري", "Monthly income"), value: $income)
                    AmountField(title: T("هدف الادخار الشهري", "Monthly savings"), value: $savings)
                    if income > 0 {
                        let suggested = max(0, income - store.monthlyCommitments - max(savings, store.monthlyGoalPlan))
                        Button {
                            budget = suggested.rounded()
                        } label: {
                            HStack {
                                Text(T("المقترح", "Suggested"))
                                Spacer()
                                Text(Fmt.money(suggested, decimals: 0)).fontWeight(.bold)
                            }
                        }
                    }
                }
            }
            .navigationTitle(T("الميزانية", "Budget"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(T("إلغاء", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(T("حفظ", "Save")) {
                        store.settings.monthlyBudget = budget
                        store.settings.expectedIncome = income
                        store.settings.savingsTarget = savings
                        store.settings.payday = payday
                        dismiss()
                    }.fontWeight(.bold)
                }
            }
            .onAppear {
                budget = store.settings.monthlyBudget
                income = store.settings.expectedIncome
                savings = store.settings.savingsTarget
                payday = store.settings.payday
            }
        }
    }
}

// MARK: - Afford

struct AffordView: View {
    @Environment(Store.self) private var store
    @State private var price: Double = 0
    @State private var name = ""

    var body: some View {
        let info = store.cycleInfo()
        let newRemaining = info.remaining - price
        let newDaily = info.daysLeft > 0 ? max(0, newRemaining) / Double(info.daysLeft) : 0
        let typical = info.budget / Double(max(1, info.daysTotal))
        Form {
            Section {
                TextField(T("وش تبي تشتري؟", "What do you want to buy?"), text: $name)
                AmountField(title: T("السعر", "Price"), value: $price)
            }
            .listRowBackground(Theme.card)

            if price > 0 {
                Section(T("النتيجة", "Result")) {
                    VStack(alignment: .leading, spacing: 12) {
                        let verdict = verdictFor(newRemaining: newRemaining, newDaily: newDaily, typical: typical)
                        HStack(spacing: 10) {
                            Image(systemName: verdict.symbol).font(.title).foregroundStyle(verdict.color)
                            Text(verdict.title).font(.title3.weight(.bold))
                        }
                        Text(verdict.detail).font(.subheadline).foregroundStyle(Theme.muted)
                    }
                    .padding(.vertical, 6)
                    LabeledContent(T("ميزانيتك اليومية الآن", "Daily budget now")) { Money(value: info.allowanceToday, decimals: 0) }
                    LabeledContent(T("بعد الشراء", "After buying")) { Money(value: newDaily, color: newDaily < typical * 0.6 ? Theme.spend : Theme.income, decimals: 0) }
                    LabeledContent(T("باقي الدورة بعد الشراء", "Left this cycle after")) { Money(value: newRemaining, color: newRemaining < 0 ? Theme.spend : .primary, decimals: 0) }
                    if newRemaining < 0 {
                        let perMonth = max(1, store.settings.savingsTarget > 0 ? store.settings.savingsTarget : info.budget * 0.15)
                        LabeledContent(T("لو ادّخرت له شهرياً \(Fmt.money(perMonth, decimals: 0))", "Saving \(Fmt.money(perMonth, decimals: 0)) a month")) {
                            Text(T("خلال \(Int((price / perMonth).rounded(.up))) شهر", "\(Int((price / perMonth).rounded(.up))) months")).fontWeight(.semibold)
                        }
                    }
                }
                .listRowBackground(Theme.card)
            }
        }
        .screenBackground()
        .navigationTitle(T("أقدر أشتريه؟", "Can I afford it?"))
        .onAppear { if Screenshot.current == "afford" { price = 450; name = "AirPods" } }
    }

    func verdictFor(newRemaining: Double, newDaily: Double, typical: Double) -> (title: String, detail: String, symbol: String, color: Color) {
        if newRemaining < 0 {
            return (T("لا، مو هالشهر", "Not this cycle"),
                    T("بيتعدى ميزانيتك بـ \(Fmt.money(-newRemaining, decimals: 0)). خطط له من الدورة الجاية أو حطه هدف ادخار.",
                      "It would put you \(Fmt.money(-newRemaining, decimals: 0)) over budget. Plan it for next cycle or make it a goal."),
                    "xmark.octagon.fill", Theme.spend)
        }
        if newDaily < typical * 0.6 {
            return (T("ممكن، بس بيضيّق عليك", "Possible, but tight"),
                    T("بتنزل ميزانيتك اليومية إلى \(Fmt.money(newDaily, decimals: 0)) لباقي الدورة.", "Your daily budget drops to \(Fmt.money(newDaily, decimals: 0)) for the rest of the cycle."),
                    "exclamationmark.triangle.fill", Theme.warn)
        }
        return (T("إيه، تقدر", "Yes, you can"),
                T("بتبقى ميزانيتك اليومية مريحة: \(Fmt.money(newDaily, decimals: 0)).", "Your daily budget stays comfortable: \(Fmt.money(newDaily, decimals: 0))."),
                "checkmark.seal.fill", Theme.income)
    }
}
