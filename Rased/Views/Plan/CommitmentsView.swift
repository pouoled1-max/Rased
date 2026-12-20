import SwiftUI

extension CommitmentType {
    var title: String {
        switch self {
        case .bill: return T("فاتورة", "Bill")
        case .subscription: return T("اشتراك", "Subscription")
        case .installment: return T("أقساط (تابي، تمارا…)", "Installments")
        case .rent: return T("إيجار", "Rent")
        case .loan: return T("قرض / تمويل", "Loan")
        case .family: return T("مصروف عائلة", "Family")
        case .other: return T("أخرى", "Other")
        }
    }

    var defaultCategory: String {
        switch self {
        case .bill: return Cat.bills
        case .subscription: return Cat.subscriptions
        case .installment, .loan: return Cat.loans
        case .rent: return Cat.home
        case .family: return Cat.family
        case .other: return Cat.other
        }
    }
}

extension Frequency {
    var title: String {
        switch self {
        case .weekly: return T("أسبوعي", "Weekly")
        case .monthly: return T("شهري", "Monthly")
        case .quarterly: return T("كل ٣ أشهر", "Quarterly")
        case .yearly: return T("سنوي", "Yearly")
        }
    }
}

struct CommitmentsView: View {
    @Environment(Store.self) private var store
    @State private var editing: Commitment?

    var body: some View {
        let now = Date()
        let due = Engine.dueItems(commitments: store.commitments, from: now, to: now.addingTimeInterval(86400 * 35))
        let suggestions = Engine.recurringSuggestions(store.transactions, commitments: store.commitments)
        List {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(T("تكلفة التزاماتك شهرياً", "Monthly cost")).font(.caption).foregroundStyle(Theme.muted)
                        Money(value: store.monthlyCommitments, font: Theme.money(26), decimals: 0)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(T("بالسنة", "Per year")).font(.caption).foregroundStyle(Theme.muted)
                        Money(value: store.monthlyCommitments * 12, font: Theme.money(18), color: Theme.muted, decimals: 0)
                    }
                }
            }
            .listRowBackground(Theme.card)

            if !due.isEmpty {
                Section(T("القادم خلال ٣٥ يوم", "Next 35 days")) {
                    ForEach(due) { item in
                        let days = Engine.days(from: now, to: item.date)
                        HStack(spacing: 12) {
                            CategoryIcon(category: store.category(item.commitment.categoryID), size: 38)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.commitment.name).font(.subheadline.weight(.semibold))
                                Text("\(Fmt.date(item.date, "EEEEdMMM")) · \(days < 0 ? T("متأخر", "overdue") : Fmt.inDays(days))")
                                    .font(.caption).foregroundStyle(days < 0 ? Theme.spend : Theme.muted)
                            }
                            Spacer()
                            Money(value: item.amount, font: .subheadline.weight(.bold), decimals: 0)
                        }
                        .swipeActions {
                            Button {
                                store.markCommitmentPaid(item.commitment.id)
                            } label: { Label(T("تم الدفع", "Paid"), systemImage: "checkmark") }
                            .tint(Theme.income)
                        }
                    }
                }
                .listRowBackground(Theme.card)
            }

            Section(T("كل الالتزامات", "All commitments")) {
                if store.commitments.isEmpty {
                    EmptyState(symbol: "calendar.badge.plus", title: T("ما أضفت التزامات بعد", "No commitments yet"),
                               subtitle: T("أضف الإيجار والاشتراكات والأقساط. راصد يربطها برسائل البنك تلقائياً لما تندفع.",
                                           "Add rent, subscriptions and installments. Rased links them to bank SMS when paid."))
                }
                ForEach(store.commitments) { c in
                    Button { editing = c } label: { CommitmentRow(c: c) }.buttonStyle(.plain)
                }
                .onDelete { idx in idx.map { store.commitments[$0].id }.forEach { store.deleteCommitment($0) } }
                Button {
                    editing = Commitment(name: "", amount: 0, categoryID: Cat.bills, type: .bill, frequency: .monthly,
                                         nextDue: Engine.calendar.date(byAdding: .day, value: 7, to: Date())!)
                } label: { Label(T("إضافة التزام", "Add commitment"), systemImage: "plus.circle.fill").fontWeight(.semibold) }
            }
            .listRowBackground(Theme.card)

            if !suggestions.isEmpty {
                Section {
                    ForEach(suggestions) { s in
                        HStack(spacing: 12) {
                            CategoryIcon(category: store.category(s.categoryID), size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.name).font(.subheadline.weight(.semibold))
                                Text(T("تكررت \(s.occurrences) مرات حوالي يوم \(s.dayOfMonth)", "Seen \(s.occurrences)× around day \(s.dayOfMonth)"))
                                    .font(.caption).foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            Money(value: s.amount, font: .subheadline.weight(.bold), decimals: 0)
                            Button {
                                editing = commitment(from: s)
                            } label: { Image(systemName: "plus.circle.fill").font(.title3) }
                            .buttonStyle(.borderless)
                            .tint(Theme.brand)
                        }
                    }
                } header: {
                    Label(T("لقيتها تتكرر في عملياتك", "Found repeating in your spending"), systemImage: "sparkles")
                }
                .listRowBackground(Theme.card)
            }
        }
        .screenBackground()
        .navigationTitle(T("الالتزامات", "Commitments"))
        .sheet(item: $editing) { CommitmentEditor(commitment: $0) }
    }

    func commitment(from s: Engine.RecurringSuggestion) -> Commitment {
        let cal = Engine.calendar
        var comps = cal.dateComponents([.year, .month], from: Date())
        comps.day = min(28, s.dayOfMonth)
        var due = cal.date(from: comps) ?? Date()
        if due < cal.startOfDay(for: Date()) { due = cal.date(byAdding: .month, value: 1, to: due) ?? due }
        let type: CommitmentType = s.categoryID == Cat.subscriptions ? .subscription : (s.categoryID == Cat.loans ? .installment : .bill)
        return Commitment(name: s.name, amount: s.amount, categoryID: s.categoryID, type: type, frequency: .monthly,
                          nextDue: due, matchKeyword: s.name)
    }
}

struct CommitmentRow: View {
    @Environment(Store.self) private var store
    let c: Commitment

    var body: some View {
        HStack(spacing: 12) {
            CategoryIcon(category: store.category(c.categoryID), size: 38)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(c.name).font(.subheadline.weight(.semibold))
                    if !c.active { Pill(text: T("منتهي", "Done"), color: Theme.muted) }
                }
                if let total = c.installmentsTotal {
                    HStack(spacing: 6) {
                        Bar(value: Double(c.installmentsPaid) / Double(max(1, total)), color: Theme.commit, height: 5).frame(width: 70)
                        Text(T("\(c.installmentsPaid)/\(total) مدفوع", "\(c.installmentsPaid)/\(total) paid")).font(.caption2).foregroundStyle(Theme.muted)
                    }
                } else {
                    Text("\(c.frequency.title) · \(T("القادم", "next")) \(Fmt.shortDate(c.nextDue))").font(.caption).foregroundStyle(Theme.muted)
                }
            }
            Spacer()
            Money(value: c.amount, font: .subheadline.weight(.bold), decimals: 0)
        }
        .opacity(c.active ? 1 : 0.55)
    }
}

struct CommitmentEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var commitment: Commitment
    @State private var isInstallment = false
    @State private var total = 4

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(T("الاسم (مثلاً: نتفلكس، إيجار)", "Name (e.g. Netflix, rent)"), text: $commitment.name)
                    AmountField(title: T("المبلغ", "Amount"), value: $commitment.amount)
                    Picker(T("النوع", "Type"), selection: $commitment.type) {
                        ForEach(CommitmentType.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .onChange(of: commitment.type) { _, t in
                        commitment.categoryID = t.defaultCategory
                        isInstallment = t == .installment
                    }
                    Picker(T("يتكرر", "Repeats"), selection: $commitment.frequency) {
                        ForEach(Frequency.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    DatePicker(T("الموعد القادم", "Next due"), selection: $commitment.nextDue, displayedComponents: .date)
                }
                .listRowBackground(Theme.card)

                Section {
                    Toggle(T("عدد أقساط محدد", "Fixed number of payments"), isOn: $isInstallment)
                    if isInstallment {
                        Stepper(T("عدد الأقساط: \(total)", "Payments: \(total)"), value: $total, in: 2...60)
                        Stepper(T("المدفوع: \(commitment.installmentsPaid)", "Paid so far: \(commitment.installmentsPaid)"),
                                value: $commitment.installmentsPaid, in: 0...max(0, total - 1))
                    }
                } footer: {
                    Text(T("مثل تابي وتمارا: ٤ أقساط. ينتهي الالتزام تلقائياً بعد آخر قسط.", "Like Tabby/Tamara: 4 payments. Ends automatically after the last one."))
                }
                .listRowBackground(Theme.card)

                Section {
                    TextField(T("كلمة في رسالة البنك (مثلاً NETFLIX)", "Word in the bank SMS (e.g. NETFLIX)"),
                              text: Binding(get: { commitment.matchKeyword ?? "" }, set: { commitment.matchKeyword = $0.isEmpty ? nil : $0 }))
                        .textInputAutocapitalization(.characters)
                    Picker(T("القسم", "Category"), selection: $commitment.categoryID) {
                        ForEach(store.spendingCategories) { Text(Lang.isArabic ? $0.nameAR : $0.nameEN).tag($0.id) }
                    }
                    Toggle(T("ذكّرني قبلها بيوم", "Remind me a day before"), isOn: $commitment.remind)
                    Toggle(T("نشط", "Active"), isOn: $commitment.active)
                } footer: {
                    Text(T("لما توصل رسالة دفع فيها هذه الكلمة وبمبلغ قريب، يعتبرها راصد مدفوعة وينقل الموعد للدورة الجاية.",
                           "When a payment SMS with this word and a similar amount arrives, Rased marks it paid and moves the date forward."))
                }
                .listRowBackground(Theme.card)

                if store.commitments.contains(where: { $0.id == commitment.id }) {
                    Section {
                        Button(T("تم الدفع الآن", "Mark paid now")) {
                            store.markCommitmentPaid(commitment.id)
                            dismiss()
                        }
                        Button(T("حذف", "Delete"), role: .destructive) {
                            store.deleteCommitment(commitment.id)
                            dismiss()
                        }
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .screenBackground()
            .navigationTitle(commitment.name.isEmpty ? T("التزام جديد", "New commitment") : commitment.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(T("إلغاء", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(T("حفظ", "Save")) {
                        var c = commitment
                        c.installmentsTotal = isInstallment ? total : nil
                        if c.matchKeyword == nil { c.matchKeyword = c.name }
                        store.upsert(c)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(commitment.name.trimmed.isEmpty || commitment.amount <= 0)
                }
            }
            .onAppear {
                isInstallment = commitment.installmentsTotal != nil
                total = commitment.installmentsTotal ?? 4
            }
        }
    }
}
