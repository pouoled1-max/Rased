import SwiftUI

struct TransactionDetailView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Transaction
    @State private var pendingCategory: String?
    @State private var renameEverywhere = false
    @State private var showSMS = false
    @State private var confirmDelete = false
    private let original: Transaction

    init(tx: Transaction) {
        original = tx
        _draft = State(initialValue: tx)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section { header }
                    .listRowBackground(Color.clear)

                Section(T("القسم", "Category")) {
                    CategoryGrid(categories: categoriesForFlow, selected: draft.categoryID) { id in
                        if id != draft.categoryID {
                            if !(draft.rawMerchant ?? draft.merchant).trimmed.isEmpty && draft.flow != .income {
                                pendingCategory = id
                            } else {
                                draft.categoryID = id
                            }
                        }
                    }
                }
                .listRowBackground(Theme.card)

                Section(T("التفاصيل", "Details")) {
                    TextField(T("اسم التاجر أو الوصف", "Merchant or description"), text: $draft.merchant)
                    if draft.merchant != original.merchant && !(original.rawMerchant ?? "").isEmpty {
                        Toggle(T("غيّر الاسم لكل عمليات هذا التاجر", "Rename for all transactions from this merchant"), isOn: $renameEverywhere)
                    }
                    DatePicker(T("التاريخ", "Date"), selection: $draft.date)
                    Picker(T("الحساب", "Account"), selection: $draft.accountID) {
                        Text(T("بدون", "None")).tag(String?.none)
                        ForEach(store.accounts) { Text($0.name).tag(String?.some($0.id)) }
                    }
                    TextField(T("ملاحظة", "Note"), text: Binding(get: { draft.note ?? "" }, set: { draft.note = $0.isEmpty ? nil : $0 }), axis: .vertical)
                }
                .listRowBackground(Theme.card)

                Section {
                    Toggle(isOn: $draft.excluded) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(T("لا تحسبها في الميزانية", "Don't count in budget"))
                            Text(T("مثل مبلغ دفعته عن غيرك وبيرجع لك.", "e.g. something you paid for someone who'll pay you back."))
                                .font(.caption).foregroundStyle(Theme.muted)
                        }
                    }
                    if draft.flow == .expense && !store.commitments.isEmpty {
                        Picker(T("التزام مرتبط", "Linked commitment"), selection: $draft.commitmentID) {
                            Text(T("بدون", "None")).tag(UUID?.none)
                            ForEach(store.commitments) { Text($0.name).tag(UUID?.some($0.id)) }
                        }
                    }
                } footer: {
                    if draft.commitmentID != nil {
                        Text(T("العمليات المرتبطة بالتزام ما تنخصم من ميزانيتك اليومية، لأنها محجوزة مسبقاً.",
                               "Payments linked to a commitment don't reduce your daily budget; they were reserved already."))
                    }
                }
                .listRowBackground(Theme.card)

                if let sms = draft.smsText {
                    Section(T("رسالة البنك", "Bank SMS")) {
                        Text(sms)
                            .font(.footnote.monospaced())
                            .textSelection(.enabled)
                            .environment(\.layoutDirection, sms.rxMatches(#"[\u0600-\u06FF]"#) ? .rightToLeft : .leftToRight)
                        if let bal = draft.balanceAfter {
                            LabeledContent(T("الرصيد بعد العملية", "Balance after")) { Money(value: bal) }
                        }
                        if let fee = draft.fee {
                            LabeledContent(T("رسوم", "Fee")) { Money(value: fee) }
                        }
                    }
                    .listRowBackground(Theme.card)
                }

                Section {
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label(T("حذف العملية", "Delete transaction"), systemImage: "trash")
                    }
                }
                .listRowBackground(Theme.card)
            }
            .screenBackground()
            .navigationTitle(T("تفاصيل العملية", "Transaction"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(T("إلغاء", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(T("حفظ", "Save")) { save() }.fontWeight(.bold) }
            }
            .confirmationDialog(T("تغيير القسم", "Change category"), isPresented: Binding(get: { pendingCategory != nil }, set: { if !$0 { pendingCategory = nil } }), titleVisibility: .visible) {
                Button(T("كل عمليات \(draft.title) (وتذكّرها)", "All from \(draft.title) (remember)")) {
                    if let c = pendingCategory {
                        draft.categoryID = c
                        store.setCategory(original, to: c, rememberForMerchant: true)
                    }
                    pendingCategory = nil
                }
                Button(T("هذه العملية فقط", "Just this one")) {
                    if let c = pendingCategory { draft.categoryID = c }
                    pendingCategory = nil
                }
                Button(T("إلغاء", "Cancel"), role: .cancel) { pendingCategory = nil }
            }
            .confirmationDialog(T("حذف العملية؟", "Delete this transaction?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(T("حذف", "Delete"), role: .destructive) {
                    store.delete(original.id)
                    dismiss()
                }
            }
        }
    }

    var categoriesForFlow: [Category] {
        switch draft.flow {
        case .income, .refund: return store.categories.filter { ($0.kind == .income || $0.kind == .internalMove) && !$0.hidden }
        default: return store.categories.filter { ($0.kind == .spending || $0.kind == .internalMove) && !$0.hidden }
        }
    }

    var header: some View {
        let cat = store.category(draft.categoryID)
        return VStack(spacing: 10) {
            CategoryIcon(category: cat, size: 60)
            Text(draft.title).font(.title3.weight(.bold)).multilineTextAlignment(.center)
            Group {
                switch draft.flow {
                case .expense: BigMoney(value: -draft.amount, size: 38)
                case .income, .refund: BigMoney(value: draft.amount, size: 38, color: Theme.income)
                case .internalTransfer: BigMoney(value: draft.amount, size: 38, color: Theme.muted)
                }
            }
            HStack(spacing: 6) {
                Pill(text: Lang.isArabic ? cat.nameAR : cat.nameEN, color: Color(hex: cat.colorHex))
                Pill(text: sourceName, symbol: sourceSymbol, color: Theme.muted)
                if draft.flow == .internalTransfer {
                    Pill(text: T("لا تنحسب", "Not counted"), symbol: "arrow.left.arrow.right", color: Theme.muted)
                }
            }
            Text("\(Fmt.date(draft.date, "EEEEdMMMMy")) · \(Fmt.time(draft.date))").font(.footnote).foregroundStyle(Theme.muted)
            if let orig = draft.originalAmount, let cur = draft.originalCurrency {
                Text(T("المبلغ الأصلي \(Fmt.number(orig)) \(cur)", "Original amount \(Fmt.number(orig)) \(cur)"))
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity)
    }

    var sourceName: String {
        switch draft.source {
        case .sms: return T("من رسالة البنك", "From bank SMS")
        case .manual: return T("يدوي", "Manual")
        case .wallet: return "Apple Pay"
        case .demo: return T("تجريبي", "Demo")
        }
    }

    var sourceSymbol: String {
        switch draft.source {
        case .sms: return "message.fill"
        case .manual: return "hand.tap.fill"
        case .wallet: return "wallet.pass.fill"
        case .demo: return "sparkles"
        }
    }

    func save() {
        if draft.commitmentID != original.commitmentID {
            store.link(original, to: draft.commitmentID)
        }
        if draft.merchant != original.merchant && renameEverywhere {
            store.renameMerchant(original, to: draft.merchant, everywhere: true)
        }
        var final = draft
        if let current = store.transactions.first(where: { $0.id == original.id }) {
            final.commitmentID = draft.commitmentID ?? current.commitmentID
            if draft.commitmentID == nil { final.commitmentID = nil }
        }
        store.update(final)
        dismiss()
    }
}

// MARK: - Category grid

struct CategoryGrid: View {
    let categories: [Category]
    let selected: String
    let onPick: (String) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 12) {
            ForEach(categories) { c in
                Button { onPick(c.id) } label: {
                    VStack(spacing: 5) {
                        CategoryIcon(category: c, size: 44)
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(c.id == selected ? Color(hex: c.colorHex) : .clear, lineWidth: 2.5))
                        Text(Lang.isArabic ? c.nameAR : c.nameEN)
                            .font(.caption2.weight(c.id == selected ? .bold : .regular))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .frame(height: 26)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 6)
    }
}
