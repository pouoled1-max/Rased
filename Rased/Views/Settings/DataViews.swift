import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - Accounts

struct AccountsView: View {
    @Environment(Store.self) private var store
    @State private var editing: Account?

    var body: some View {
        List {
            Section {
                if store.accounts.isEmpty {
                    EmptyState(symbol: "building.columns", title: T("ما فيه حسابات بعد", "No accounts yet"),
                               subtitle: T("تنضاف تلقائياً من أول رسالة لكل بطاقة.", "They're added automatically from each card's first SMS."))
                }
                ForEach(store.accounts) { a in
                    Button { editing = a } label: {
                        HStack(spacing: 12) {
                            Circle().fill(Color(hex: Banks.info(a.bank).colorHex)).frame(width: 34, height: 34)
                                .overlay(Image(systemName: icon(a.type)).font(.footnote.weight(.bold)).foregroundStyle(.white))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(a.name).font(.subheadline.weight(.semibold))
                                Text(a.includeInBudget ? T("محسوب في الميزانية", "Counted in budget") : T("غير محسوب", "Not counted"))
                                    .font(.caption).foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            if let b = a.balance { Money(value: b, font: .subheadline.weight(.bold), decimals: 0) }
                        }
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    editing = Account(id: "cash-\(UUID().uuidString.prefix(6))", bank: "cash", last4: nil, name: T("كاش", "Cash"), type: .cash)
                } label: { Label(T("إضافة حساب كاش", "Add a cash wallet"), systemImage: "plus.circle.fill") }
            } footer: {
                Text(T("الرصيد يتحدث من آخر رسالة فيها «الرصيد». بطاقات الشركة أو الحسابات اللي ما تبيها في ميزانيتك، أطفئ «محسوب في الميزانية».",
                       "Balances update from the latest SMS that shows one. Turn off “Counted in budget” for company cards or accounts you don't budget."))
            }
            .listRowBackground(Theme.card)
        }
        .screenBackground()
        .navigationTitle(T("الحسابات", "Accounts"))
        .sheet(item: $editing) { AccountEditor(account: $0) }
    }

    func icon(_ t: AccountType) -> String {
        switch t {
        case .debit: return "creditcard"
        case .credit: return "creditcard.fill"
        case .wallet: return "wallet.pass.fill"
        case .cash: return "banknote.fill"
        }
    }
}

struct AccountEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var account: Account
    @State private var balanceText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(T("الاسم", "Name"), text: $account.name)
                    Picker(T("البنك", "Bank"), selection: $account.bank) {
                        ForEach(Banks.all, id: \.id) { Text(Lang.isArabic ? $0.nameAR : $0.nameEN).tag($0.id) }
                    }
                    Picker(T("النوع", "Type"), selection: $account.type) {
                        Text(T("مدى / حساب جاري", "Debit")).tag(AccountType.debit)
                        Text(T("بطاقة ائتمانية", "Credit card")).tag(AccountType.credit)
                        Text(T("محفظة", "Wallet")).tag(AccountType.wallet)
                        Text(T("كاش", "Cash")).tag(AccountType.cash)
                    }
                    TextField(T("الرصيد الحالي (اختياري)", "Current balance (optional)"), text: $balanceText)
                        .keyboardType(.decimalPad)
                    Toggle(T("محسوب في الميزانية", "Counted in budget"), isOn: $account.includeInBudget)
                    Toggle(T("إخفاء من الرئيسية", "Hide from Home"), isOn: $account.hidden)
                }
                .listRowBackground(Theme.card)
                if store.accounts.contains(where: { $0.id == account.id }) {
                    Section {
                        Button(T("حذف الحساب", "Delete account"), role: .destructive) {
                            store.accounts.removeAll { $0.id == account.id }
                            store.changed(reschedule: false)
                            dismiss()
                        }
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .screenBackground()
            .navigationTitle(account.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(T("إلغاء", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(T("حفظ", "Save")) {
                        var a = account
                        if let b = Double(SMSParser.normalize(balanceText).replacingOccurrences(of: ",", with: "")) {
                            if a.balance != b { a.balance = b; a.balanceDate = Date() }
                        } else if balanceText.trimmed.isEmpty {
                            a.balance = nil
                        }
                        if let i = store.accounts.firstIndex(where: { $0.id == a.id }) { store.accounts[i] = a } else { store.accounts.append(a) }
                        store.changed()
                        dismiss()
                    }.fontWeight(.bold)
                }
            }
            .onAppear { balanceText = account.balance.map { Fmt.number($0, decimals: 2) } ?? "" }
        }
    }
}

// MARK: - Categories

struct CategoriesView: View {
    @Environment(Store.self) private var store

    var body: some View {
        @Bindable var store = store
        List {
            ForEach([CategoryKind.spending, .income], id: \.self) { kind in
                Section(kind == .spending ? T("المصروفات", "Spending") : T("الدخل", "Income")) {
                    ForEach($store.categories) { $c in
                        if c.kind == kind {
                            HStack(spacing: 12) {
                                CategoryIcon(category: c, size: 32)
                                TextField("", text: Lang.isArabic ? $c.nameAR : $c.nameEN)
                                Spacer()
                                Toggle("", isOn: Binding(get: { !c.hidden }, set: { c.hidden = !$0 })).labelsHidden()
                            }
                        }
                    }
                }
                .listRowBackground(Theme.card)
            }
        }
        .screenBackground()
        .navigationTitle(T("الأقسام", "Categories"))
        .onDisappear { store.changed(reschedule: false) }
    }
}

// MARK: - Rules

struct RulesView: View {
    @Environment(Store.self) private var store

    var body: some View {
        let rules = store.rules.values.sorted { $0.key < $1.key }
        List {
            Section {
                if rules.isEmpty {
                    EmptyState(symbol: "wand.and.stars", title: T("ما فيه قواعد بعد", "No rules yet"),
                               subtitle: T("لما تغيّر قسم عملية وتختار «كل عمليات التاجر»، تنحفظ هنا وتنطبق على كل اللي جاي.",
                                           "When you change a category and pick “all from this merchant”, the rule is saved here."))
                }
                ForEach(rules, id: \.key) { r in
                    HStack(spacing: 12) {
                        if let c = r.categoryID { CategoryIcon(category: store.category(c), size: 30) }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.rename ?? r.key).font(.subheadline.weight(.semibold))
                            Text(r.categoryID.map { Lang.isArabic ? store.category($0).nameAR : store.category($0).nameEN } ?? T("اسم فقط", "Name only"))
                                .font(.caption).foregroundStyle(Theme.muted)
                        }
                    }
                }
                .onDelete { idx in
                    for i in idx { store.rules.removeValue(forKey: rules[i].key) }
                    store.changed(reschedule: false)
                }
            }
            .listRowBackground(Theme.card)
        }
        .screenBackground()
        .navigationTitle(T("قواعد التجار", "Merchant rules"))
    }
}

// MARK: - Backup and data

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct CSVDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    var text: String

    init(text: String) { self.text = text }
    init(configuration: ReadConfiguration) throws {
        text = String(data: configuration.file.regularFileContents ?? Data(), encoding: .utf8) ?? ""
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(("\u{FEFF}" + text).utf8))
    }
}

struct DataView: View {
    @Environment(Store.self) private var store
    @State private var exportBackup = false
    @State private var exportCSV = false
    @State private var importing = false
    @State private var confirmErase = false
    @State private var message: String?

    var body: some View {
        Form {
            Section {
                Button { exportBackup = true } label: { Label(T("حفظ نسخة احتياطية", "Save a backup"), systemImage: "arrow.down.doc.fill") }
                Button { importing = true } label: { Label(T("استرجاع نسخة احتياطية", "Restore a backup"), systemImage: "arrow.up.doc.fill") }
            } footer: {
                Text(T("مهم: التطبيق مثبت عن طريق SideStore. احفظ نسخة احتياطية في «الملفات» أو iCloud Drive كل فترة، عشان لو انحذف التطبيق ترجع بياناتك.",
                       "Important: the app is sideloaded. Save a backup to Files or iCloud Drive now and then so you can restore if the app is removed."))
            }
            .listRowBackground(Theme.card)

            Section {
                Button { exportCSV = true } label: { Label(T("تصدير العمليات (Excel / CSV)", "Export transactions (CSV)"), systemImage: "tablecells.fill") }
            }
            .listRowBackground(Theme.card)

            Section {
                Button {
                    DemoData.fill(store)
                    message = T("تمت إضافة بيانات تجريبية.", "Demo data added.")
                } label: { Label(T("تعبئة ببيانات تجريبية", "Fill with demo data"), systemImage: "sparkles") }
                Button(role: .destructive) { confirmErase = true } label: { Label(T("حذف كل البيانات", "Erase all data"), systemImage: "trash.fill") }
            } footer: {
                if let message { Text(message) }
            }
            .listRowBackground(Theme.card)
        }
        .screenBackground()
        .navigationTitle(T("البيانات", "Data"))
        .fileExporter(isPresented: $exportBackup, document: BackupDocument(data: (try? JSONEncoder.rased.encode(store.savedData)) ?? Data()),
                      contentType: .json, defaultFilename: "Rased-backup-\(String(ISO8601DateFormatter().string(from: Date()).prefix(10)))") { result in
            if case .success = result { message = T("✓ انحفظت النسخة.", "✓ Backup saved.") }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            if let data = try? Data(contentsOf: url), let saved = try? JSONDecoder.rased.decode(SavedData.self, from: data) {
                store.apply(saved)
                store.saveNow()
                store.changed()
                message = T("✓ تم الاسترجاع: \(saved.transactions.count) عملية.", "✓ Restored \(saved.transactions.count) transactions.")
            } else {
                message = T("الملف غير صالح.", "That file isn't a Rased backup.")
            }
        }
        .background(
            Color.clear.fileExporter(isPresented: $exportCSV, document: CSVDocument(text: store.csv()), contentType: .commaSeparatedText,
                                     defaultFilename: "Rased-transactions") { _ in }
        )
        .confirmationDialog(T("حذف كل البيانات؟ ما تقدر ترجعها إلا من نسخة احتياطية.", "Erase everything? Only a backup can bring it back."),
                            isPresented: $confirmErase, titleVisibility: .visible) {
            Button(T("حذف الكل", "Erase all"), role: .destructive) {
                store.eraseAll()
                message = T("تم الحذف.", "Erased.")
            }
        }
    }
}
