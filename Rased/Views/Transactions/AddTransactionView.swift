import SwiftUI
import UIKit

struct AddTransactionView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var income: Bool
    @State private var amountText = ""
    @State private var merchant = ""
    @State private var categoryID = Cat.food
    @State private var date = Date()
    @State private var accountID: String?
    @State private var note = ""
    @State private var pasteResult: String?
    @FocusState private var amountFocused: Bool

    init(startIncome: Bool = false) {
        _income = State(initialValue: startIncome)
        _categoryID = State(initialValue: startIncome ? Cat.salary : Cat.food)
    }

    var amount: Double {
        Double(SMSParser.normalize(amountText).replacingOccurrences(of: ",", with: "")) ?? 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 14) {
                        Picker("", selection: $income) {
                            Text(T("مصروف", "Expense")).tag(false)
                            Text(T("دخل", "Income")).tag(true)
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: income) { _, isIncome in categoryID = isIncome ? Cat.salary : Cat.food }

                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            TextField("0", text: $amountText)
                                .keyboardType(.decimalPad)
                                .font(Theme.money(48))
                                .multilineTextAlignment(.center)
                                .focused($amountFocused)
                                .foregroundStyle(income ? Theme.income : .primary)
                            Text(Fmt.currency).font(.title3.weight(.semibold)).foregroundStyle(Theme.muted)
                        }
                        .environment(\.layoutDirection, .leftToRight)
                        TextField(income ? T("من وين؟ (اختياري)", "From where? (optional)") : T("وين صرفت؟", "Where did you spend?"), text: $merchant)
                            .multilineTextAlignment(.center)
                            .font(.headline)
                    }
                    .padding(.vertical, 6)
                }
                .listRowBackground(Theme.card)

                Section(T("القسم", "Category")) {
                    CategoryGrid(categories: income ? store.incomeCategories : store.spendingCategories, selected: categoryID) { categoryID = $0 }
                }
                .listRowBackground(Theme.card)

                Section {
                    DatePicker(T("التاريخ", "Date"), selection: $date)
                    Picker(T("الحساب", "Account"), selection: $accountID) {
                        Text(T("بدون / كاش", "None / cash")).tag(String?.none)
                        ForEach(store.accounts) { Text($0.name).tag(String?.some($0.id)) }
                    }
                    TextField(T("ملاحظة", "Note"), text: $note)
                }
                .listRowBackground(Theme.card)

                Section {
                    Button {
                        pasteSMS()
                    } label: {
                        Label(T("الصق رسالة بنك من الحافظة", "Paste a bank SMS"), systemImage: "doc.on.clipboard")
                    }
                    NavigationLink {
                        BulkImportView()
                    } label: {
                        Label(T("إضافة عدة رسائل قديمة", "Import several old messages"), systemImage: "tray.and.arrow.down")
                    }
                } footer: {
                    if let pasteResult { Text(pasteResult).font(.footnote.weight(.semibold)) }
                    else { Text(T("انسخ رسالة البنك من تطبيق الرسائل، وراصد يقرأ المبلغ والتاجر تلقائياً.", "Copy the bank SMS in Messages and Rased reads it for you.")) }
                }
                .listRowBackground(Theme.card)
            }
            .screenBackground()
            .navigationTitle(T("عملية جديدة", "New transaction"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(T("إلغاء", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(T("حفظ", "Save")) {
                        store.addManual(amount: amount, income: income, categoryID: categoryID, merchant: merchant, date: date,
                                        accountID: accountID, note: note.trimmed.isEmpty ? nil : note)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(amount <= 0)
                }
            }
            .onAppear { if Screenshot.current == nil { amountFocused = true } else { amountText = "36" ; merchant = "Al Romansiah" } }
        }
    }

    func pasteSMS() {
        guard let text = UIPasteboard.general.string, !text.trimmed.isEmpty else {
            pasteResult = T("الحافظة فاضية. انسخ رسالة البنك أولاً.", "Clipboard is empty. Copy the bank SMS first.")
            return
        }
        let result = store.ingestSMS(text: text, sender: nil, receivedAt: Date(), realtime: false, notify: false)
        switch result.status {
        case .added:
            pasteResult = T("✓ تمت الإضافة: \(result.summary)", "✓ Added: \(result.summary)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { dismiss() }
        case .duplicate:
            pasteResult = T("هذه العملية مسجلة من قبل.", "Already recorded.")
        case .ignored:
            pasteResult = T("هذه ليست عملية (رمز تحقق، عملية مرفوضة أو إعلان).", "Not a transaction (code, declined or promo).")
        case .unrecognized:
            pasteResult = T("ما قدرت أقرأها، حفظتها في «رسائل للمراجعة».", "Couldn't read it; saved to Messages to review.")
        }
    }
}

// MARK: - Bulk import

struct BulkImportView: View {
    @Environment(Store.self) private var store
    @State private var text = ""
    @State private var report: String?

    var body: some View {
        Form {
            Section {
                TextEditor(text: $text)
                    .frame(minHeight: 260)
                    .font(.footnote.monospaced())
            } header: {
                Text(T("الصق الرسائل هنا", "Paste messages here"))
            } footer: {
                Text(T("افصل بين كل رسالة والثانية بسطر فاضي. يتم تجاهل رموز التحقق والعمليات المرفوضة والمكررة.",
                       "Leave an empty line between messages. Codes, declined and duplicate messages are skipped."))
            }
            .listRowBackground(Theme.card)

            Section {
                Button {
                    if let s = UIPasteboard.general.string { text += (text.isEmpty ? "" : "\n\n") + s }
                } label: { Label(T("لصق من الحافظة", "Paste from clipboard"), systemImage: "doc.on.clipboard") }
                Button {
                    run()
                } label: { Label(T("اقرأ وأضف", "Read and add"), systemImage: "wand.and.stars") }
                .disabled(text.trimmed.isEmpty)
            } footer: {
                if let report { Text(report).font(.footnote.weight(.semibold)) }
            }
            .listRowBackground(Theme.card)
        }
        .screenBackground()
        .navigationTitle(T("استيراد رسائل", "Import messages"))
    }

    func run() {
        let normalized = text.replacingOccurrences(of: "\r", with: "")
        let chunks = normalized.components(separatedBy: "\n\n").map { $0.trimmed }.filter { !$0.isEmpty }
        var added = 0, dup = 0, ignored = 0, unread = 0
        for chunk in chunks {
            let r = store.ingestSMS(text: chunk, sender: nil, receivedAt: Date(), realtime: false, notify: false)
            switch r.status {
            case .added: added += 1
            case .duplicate: dup += 1
            case .ignored: ignored += 1
            case .unrecognized: unread += 1
            }
        }
        report = T("أضيفت \(added) · مكررة \(dup) · متجاهلة \(ignored) · للمراجعة \(unread)",
                   "Added \(added) · duplicates \(dup) · skipped \(ignored) · to review \(unread)")
        if added > 0 { text = "" }
    }
}
