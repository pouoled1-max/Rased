import SwiftUI
import UIKit

// MARK: - Goals

struct GoalsView: View {
    @Environment(Store.self) private var store
    @State private var editing: Goal?
    @State private var addingTo: Goal?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if store.goals.isEmpty {
                    CardBox {
                        EmptyState(symbol: "star.circle", title: T("ابدأ أول هدف", "Start your first goal"),
                                   subtitle: T("سيارة، سفرة، جوال جديد، صندوق طوارئ… حدد المبلغ والموعد، وراصد يقول لك كم تدّخر كل شهر.",
                                               "A car, a trip, a new phone, an emergency fund… set the amount and date and Rased tells you the monthly amount."))
                    }
                }
                ForEach(store.goals) { g in
                    GoalCard(goal: g, onAdd: { addingTo = g }, onEdit: { editing = g })
                }
                Button {
                    editing = Goal(name: "", symbol: "star.fill", colorHex: "#F59E0B", target: 0, saved: 0)
                } label: {
                    Label(T("هدف جديد", "New goal"), systemImage: "plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Theme.brand.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .foregroundStyle(Theme.brand)
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle(T("أهداف الادخار", "Savings goals"))
        .sheet(item: $editing) { GoalEditor(goal: $0) }
        .sheet(item: $addingTo) { g in AddToGoalSheet(goal: g).presentationDetents([.height(300)]) }
    }
}

struct GoalCard: View {
    let goal: Goal
    let onAdd: () -> Void
    let onEdit: () -> Void

    var body: some View {
        let color = Color(hex: goal.colorHex)
        let progress = goal.saved / max(1, goal.target)
        CardBox {
            HStack(spacing: 14) {
                ZStack {
                    Ring(progress: progress, lineWidth: 9, colors: [color.opacity(0.7), color])
                    Image(systemName: goal.symbol).font(.title2).foregroundStyle(color)
                }
                .frame(width: 74, height: 74)
                VStack(alignment: .leading, spacing: 5) {
                    Text(goal.name).font(.headline)
                    HStack(spacing: 4) {
                        Money(value: goal.saved, font: .subheadline.weight(.bold), decimals: 0)
                        Text("/").foregroundStyle(Theme.muted)
                        Money(value: goal.target, font: .subheadline, color: Theme.muted, decimals: 0)
                    }
                    Text(caption).font(.caption).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
            HStack {
                Button(action: onAdd) {
                    Label(T("أضف مبلغ", "Add money"), systemImage: "plus").font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(color)
                Spacer()
                Button(action: onEdit) { Text(T("تعديل", "Edit")).font(.subheadline) }
                    .buttonStyle(.bordered)
            }
        }
    }

    var caption: String {
        if goal.saved >= goal.target && goal.target > 0 { return T("🎉 وصلت لهدفك!", "🎉 Goal reached!") }
        guard let deadline = goal.deadline else {
            return T("\(Fmt.percent(goal.saved / max(1, goal.target))) مكتمل", "\(Fmt.percent(goal.saved / max(1, goal.target))) done")
        }
        let months = max(1, Engine.calendar.dateComponents([.month], from: Date(), to: deadline).month ?? 1)
        let need = (goal.target - goal.saved) / Double(months)
        return T("تحتاج \(Fmt.money(need, decimals: 0)) شهرياً لتوصل بحلول \(Fmt.date(deadline, "MMMMy"))",
                 "Save \(Fmt.money(need, decimals: 0)) a month to reach it by \(Fmt.date(deadline, "MMMMy"))")
    }
}

struct AddToGoalSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let goal: Goal
    @State private var amount: Double = 0
    @State private var withdraw = false

    var body: some View {
        NavigationStack {
            Form {
                Picker("", selection: $withdraw) {
                    Text(T("إيداع", "Add")).tag(false)
                    Text(T("سحب", "Withdraw")).tag(true)
                }
                .pickerStyle(.segmented)
                AmountField(title: T("المبلغ", "Amount"), value: $amount)
            }
            .navigationTitle(goal.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(T("حفظ", "Save")) {
                        store.addToGoal(goal.id, amount: withdraw ? -amount : amount)
                        dismiss()
                    }
                    .disabled(amount <= 0)
                }
            }
        }
    }
}

struct GoalEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var goal: Goal
    @State private var hasDeadline = false
    @State private var deadline = Engine.calendar.date(byAdding: .month, value: 6, to: Date())!

    static let symbols = ["star.fill", "car.fill", "airplane", "iphone", "laptopcomputer", "house.fill", "graduationcap.fill",
                          "cross.case.fill", "gift.fill", "heart.fill", "shield.fill", "camera.fill", "gamecontroller.fill", "kaaba"]
    static let colors = ["#F59E0B", "#10B981", "#3B82F6", "#8B5CF6", "#EC4899", "#EF4444", "#14B8A6", "#64748B"]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(T("اسم الهدف", "Goal name"), text: $goal.name)
                    AmountField(title: T("المبلغ المطلوب", "Target"), value: $goal.target)
                    AmountField(title: T("المدّخر حالياً", "Saved so far"), value: $goal.saved)
                    Toggle(T("له موعد", "Has a deadline"), isOn: $hasDeadline)
                    if hasDeadline {
                        DatePicker(T("الموعد", "Deadline"), selection: $deadline, displayedComponents: .date)
                    }
                }
                .listRowBackground(Theme.card)
                Section(T("الشكل", "Look")) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 10) {
                        ForEach(GoalEditor.symbols, id: \.self) { s in
                            Image(systemName: UIImage(systemName: s) == nil ? "star.fill" : s)
                                .font(.title3)
                                .frame(width: 38, height: 38)
                                .background(goal.symbol == s ? Color(hex: goal.colorHex).opacity(0.25) : Theme.card2, in: Circle())
                                .onTapGesture { goal.symbol = s }
                        }
                    }
                    HStack {
                        ForEach(GoalEditor.colors, id: \.self) { c in
                            Circle().fill(Color(hex: c)).frame(width: 30, height: 30)
                                .overlay(Circle().stroke(Color.primary, lineWidth: goal.colorHex == c ? 2.5 : 0))
                                .onTapGesture { goal.colorHex = c }
                        }
                    }
                }
                .listRowBackground(Theme.card)
                Section {
                    Toggle(T("احجزه من ميزانيتي كل شهر", "Reserve it from my budget monthly"), isOn: Binding(
                        get: { goal.monthlyPlan != nil },
                        set: { on in goal.monthlyPlan = on ? monthlyNeed : nil }))
                } footer: {
                    Text(T("يدخل في حساب «المتاح للصرف» في صفحة التخطيط.", "Counted in “Free to spend” on the Plan page."))
                }
                .listRowBackground(Theme.card)
                if store.goals.contains(where: { $0.id == goal.id }) {
                    Section {
                        Button(T("حذف الهدف", "Delete goal"), role: .destructive) {
                            store.deleteGoal(goal.id)
                            dismiss()
                        }
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .screenBackground()
            .navigationTitle(goal.name.isEmpty ? T("هدف جديد", "New goal") : goal.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(T("إلغاء", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(T("حفظ", "Save")) {
                        var g = goal
                        g.deadline = hasDeadline ? deadline : nil
                        if g.monthlyPlan != nil { g.monthlyPlan = monthlyNeed }
                        store.upsert(g)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(goal.name.trimmed.isEmpty || goal.target <= 0)
                }
            }
            .onAppear {
                hasDeadline = goal.deadline != nil
                if let d = goal.deadline { deadline = d }
            }
        }
    }

    var monthlyNeed: Double {
        let months = hasDeadline ? max(1, Engine.calendar.dateComponents([.month], from: Date(), to: deadline).month ?? 1) : 12
        return max(0, (goal.target - goal.saved) / Double(months)).rounded()
    }
}

// MARK: - Debts

struct DebtsView: View {
    @Environment(Store.self) private var store
    @State private var direction: DebtDirection = .lent
    @State private var editing: Debt?

    var body: some View {
        let list = store.debts.filter { $0.direction == direction }.sorted { !$0.settled && $1.settled }
        let open = list.filter { !$0.settled }.reduce(0) { $0 + $1.remaining }
        List {
            Section {
                Picker("", selection: $direction) {
                    Text(T("لي عند الناس", "Owed to me")).tag(DebtDirection.lent)
                    Text(T("علي للناس", "I owe")).tag(DebtDirection.borrowed)
                }
                .pickerStyle(.segmented)
                HStack {
                    Text(T("الإجمالي المفتوح", "Open total")).foregroundStyle(Theme.muted)
                    Spacer()
                    Money(value: open, font: Theme.money(22), color: direction == .lent ? Theme.income : Theme.spend, decimals: 0)
                }
            }
            .listRowBackground(Theme.card)

            Section {
                if list.isEmpty {
                    EmptyState(symbol: "person.2", title: T("ما فيه شي مسجل", "Nothing recorded"),
                               subtitle: T("سجل السلف عشان ما تنساها.", "Record IOUs so you don't forget them."))
                }
                ForEach(list) { d in
                    Button { editing = d } label: {
                        HStack(spacing: 12) {
                            Circle().fill((direction == .lent ? Theme.income : Theme.spend).opacity(0.15)).frame(width: 40, height: 40)
                                .overlay(Text(String(d.person.prefix(1))).font(.headline))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(d.person).font(.subheadline.weight(.semibold))
                                Text(d.due.map { T("الموعد \(Fmt.shortDate($0))", "Due \(Fmt.shortDate($0))") } ?? Fmt.shortDate(d.date))
                                    .font(.caption).foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            if d.settled {
                                Pill(text: T("مسدد", "Settled"), symbol: "checkmark", color: Theme.income)
                            } else {
                                VStack(alignment: .trailing, spacing: 2) {
                                    Money(value: d.remaining, font: .subheadline.weight(.bold), decimals: 0)
                                    if d.paid > 0 {
                                        Text(T("من \(Fmt.number(d.amount, decimals: 0))", "of \(Fmt.number(d.amount, decimals: 0))")).font(.caption2).foregroundStyle(Theme.muted)
                                    }
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { idx in idx.map { list[$0].id }.forEach { store.deleteDebt($0) } }
                Button {
                    editing = Debt(person: "", amount: 0, direction: direction, date: Date())
                } label: { Label(T("إضافة", "Add"), systemImage: "plus.circle.fill").fontWeight(.semibold) }
            }
            .listRowBackground(Theme.card)
        }
        .screenBackground()
        .navigationTitle(T("السلف والديون", "Loans & IOUs"))
        .sheet(item: $editing) { DebtEditor(debt: $0) }
    }
}

struct DebtEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var debt: Debt
    @State private var hasDue = false
    @State private var due = Date().addingTimeInterval(86400 * 14)
    @State private var payment: Double = 0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("", selection: $debt.direction) {
                        Text(T("سلّفته", "I lent")).tag(DebtDirection.lent)
                        Text(T("تسلّفت منه", "I borrowed")).tag(DebtDirection.borrowed)
                    }
                    .pickerStyle(.segmented)
                    TextField(T("الشخص", "Person"), text: $debt.person)
                    AmountField(title: T("المبلغ", "Amount"), value: $debt.amount)
                    DatePicker(T("التاريخ", "Date"), selection: $debt.date, displayedComponents: .date)
                    Toggle(T("له موعد سداد", "Has a due date"), isOn: $hasDue)
                    if hasDue { DatePicker(T("موعد السداد", "Due"), selection: $due, displayedComponents: .date) }
                    TextField(T("ملاحظة", "Note"), text: Binding(get: { debt.note ?? "" }, set: { debt.note = $0.isEmpty ? nil : $0 }))
                }
                .listRowBackground(Theme.card)
                if store.debts.contains(where: { $0.id == debt.id }) {
                    Section(T("سداد جزئي", "Partial payment")) {
                        AmountField(title: T("المبلغ المسدد", "Paid now"), value: $payment)
                        Button(T("سجّل السداد", "Record payment")) {
                            debt.paid = min(debt.amount, debt.paid + payment)
                            if debt.paid >= debt.amount { debt.settled = true }
                            payment = 0
                        }
                        .disabled(payment <= 0)
                        LabeledContent(T("المتبقي", "Remaining")) { Money(value: debt.remaining) }
                        Toggle(T("تم السداد بالكامل", "Fully settled"), isOn: $debt.settled)
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .screenBackground()
            .navigationTitle(debt.person.isEmpty ? T("سلفة جديدة", "New IOU") : debt.person)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(T("إلغاء", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(T("حفظ", "Save")) {
                        var d = debt
                        d.due = hasDue ? due : nil
                        store.upsert(d)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(debt.person.trimmed.isEmpty || debt.amount <= 0)
                }
            }
            .onAppear {
                hasDue = debt.due != nil
                if let d = debt.due { due = d }
            }
        }
    }
}

// MARK: - Category budgets

struct CategoryBudgetsView: View {
    @Environment(Store.self) private var store

    var body: some View {
        let info = store.cycleInfo()
        let totals = Engine.byCategory(store.transactions, from: info.start, to: info.end)
        let prev = Engine.pastCycles(4, settings: store.settings, transactions: store.transactions)
        List {
            Section {
                ForEach(store.spendingCategories) { c in
                    let spent = totals.first { $0.key == c.id }?.total ?? 0
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            CategoryIcon(category: c, size: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(Lang.isArabic ? c.nameAR : c.nameEN).font(.subheadline.weight(.semibold))
                                Text(T("هذه الدورة \(Fmt.money(spent, decimals: 0)) · متوسطك \(Fmt.money(average(c.id, prev), decimals: 0))",
                                       "This cycle \(Fmt.money(spent, decimals: 0)) · avg \(Fmt.money(average(c.id, prev), decimals: 0))"))
                                    .font(.caption2).foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            TextField(T("بدون", "None"), value: Binding(
                                get: { c.budget ?? 0 },
                                set: { v in
                                    if let i = store.categories.firstIndex(where: { $0.id == c.id }) {
                                        store.categories[i].budget = v > 0 ? v : nil
                                        store.changed(reschedule: false)
                                    }
                                }), format: .number)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                        }
                        if let b = c.budget, b > 0 {
                            Bar(value: spent / b, color: Color(hex: c.colorHex), height: 6, marker: Double(info.dayIndex) / Double(info.daysTotal))
                        }
                    }
                    .padding(.vertical, 2)
                }
            } footer: {
                Text(T("الخط العمودي يوضح وين المفروض تكون اليوم لو صرفت بشكل متساوي. ينبهك راصد عند ٨٠٪ و١٠٠٪.",
                       "The marker shows where you'd be if spending evenly. Rased alerts you at 80% and 100%."))
            }
            .listRowBackground(Theme.card)
        }
        .screenBackground()
        .navigationTitle(T("ميزانية الأقسام", "Category budgets"))
    }

    func average(_ id: String, _ cycles: [CycleSummary]) -> Double {
        let past = cycles.dropLast()
        guard !past.isEmpty else { return 0 }
        let sum = past.reduce(0) { $0 + store.spent(in: id, from: $1.start, to: $1.end) }
        return sum / Double(past.count)
    }
}
