import Foundation
import Observation

struct IngestResult {
    enum Status { case added, duplicate, ignored, unrecognized }
    var status: Status
    var transaction: Transaction?
    var reason: IgnoreReason?

    var summary: String {
        switch status {
        case .added:
            guard let t = transaction else { return "added" }
            return "\(t.flow == .income ? "+" : "-")\(Fmt.number(t.amount)) \(t.title)"
        case .duplicate: return "duplicate"
        case .ignored: return "ignored: \(reason?.rawValue ?? "")"
        case .unrecognized: return "saved to inbox"
        }
    }
}

extension Transaction {
    /// Merchant / person, or a readable name for the kind of transaction.
    var title: String {
        if !merchant.trimmed.isEmpty { return merchant }
        switch kind {
        case .salary: return T("الراتب", "Salary")
        case .transferIn: return T("تحويل وارد", "Money received")
        case .transferOut: return T("تحويل صادر", "Transfer out")
        case .withdrawal: return T("سحب نقدي", "Cash withdrawal")
        case .walletTopUp: return T("شحن محفظة", "Wallet top-up")
        case .cardPayment: return T("سداد البطاقة", "Card payment")
        case .ownTransfer: return T("بين حساباتي", "Between my accounts")
        case .refund: return T("استرداد", "Refund")
        case .fee: return T("رسوم بنكية", "Bank fee")
        case .bill: return T("سداد فاتورة", "Bill payment")
        case .loanPayment: return T("قسط", "Installment")
        case .deposit: return T("إيداع", "Deposit")
        case .onlinePurchase: return T("شراء أونلاين", "Online purchase")
        case .purchase: return T("شراء", "Purchase")
        case .otherIn: return T("مبلغ وارد", "Money in")
        case .otherOut: return T("مبلغ صادر", "Money out")
        }
    }
}

@Observable
final class Store {
    static let shared = Store()

    var transactions: [Transaction] = []
    var accounts: [Account] = []
    var categories: [Category] = BuiltIn.categories
    var commitments: [Commitment] = []
    var goals: [Goal] = []
    var debts: [Debt] = []
    var rules: [String: MerchantRule] = [:]
    var inbox: [InboxItem] = []
    var settings = Settings()
    var alertsSent: [String] = []

    @ObservationIgnored var demoMode = false
    @ObservationIgnored private var saveWork: DispatchWorkItem?

    init() {
        load()
    }

    // MARK: Files

    static var fileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("Rased", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("data.json")
    }

    var savedData: SavedData {
        SavedData(transactions: transactions, accounts: accounts, categories: categories, commitments: commitments,
                  goals: goals, debts: debts, rules: rules, inbox: inbox, settings: settings, alertsSent: alertsSent)
    }

    func load() {
        guard let data = try? Data(contentsOf: Store.fileURL),
              let saved = try? JSONDecoder.rased.decode(SavedData.self, from: data) else {
            Lang.current = settings.language
            return
        }
        apply(saved)
    }

    func apply(_ saved: SavedData) {
        transactions = saved.transactions.sorted { $0.date > $1.date }
        accounts = saved.accounts
        var cats = saved.categories
        for c in BuiltIn.categories where !cats.contains(where: { $0.id == c.id }) { cats.append(c) }
        categories = cats
        commitments = saved.commitments
        goals = saved.goals
        debts = saved.debts
        rules = saved.rules
        inbox = saved.inbox
        settings = saved.settings
        alertsSent = saved.alertsSent
        Lang.current = settings.language
    }

    func scheduleSave() {
        guard !demoMode else { return }
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveNow() }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    func saveNow() {
        guard !demoMode else { return }
        saveWork?.cancel()
        guard let data = try? JSONEncoder.rased.encode(savedData) else { return }
        try? data.write(to: Store.fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// Call after any change: saves, refreshes notifications and the widget.
    func changed(reschedule: Bool = true) {
        scheduleSave()
        if reschedule && !demoMode {
            Notifier.rescheduleAll(self)
        }
        WidgetBridge.update(self)
    }

    // MARK: Lookups

    func category(_ id: String) -> Category {
        categories.first { $0.id == id } ?? categories.first { $0.id == Cat.other } ?? BuiltIn.categories[0]
    }

    func account(_ id: String?) -> Account? {
        guard let id else { return nil }
        return accounts.first { $0.id == id }
    }

    var spendingCategories: [Category] { categories.filter { $0.kind == .spending && !$0.hidden } }
    var incomeCategories: [Category] { categories.filter { $0.kind == .income && !$0.hidden } }

    var excludedAccounts: Set<String> { Set(accounts.filter { !$0.includeInBudget }.map(\.id)) }

    func cycleInfo(now: Date = Date()) -> CycleInfo {
        Engine.cycleInfo(now: now, settings: settings, transactions: transactions, commitments: commitments,
                         excludedAccounts: excludedAccounts)
    }

    func spent(in categoryID: String, from: Date, to: Date) -> Double {
        transactions.filter { $0.categoryID == categoryID && $0.date >= from && $0.date < to }.reduce(0) { $0 + $1.spendValue }
    }

    var totalBalance: Double? {
        let known = accounts.filter { !$0.hidden && $0.type != .credit }.compactMap(\.balance)
        return known.isEmpty ? nil : known.reduce(0, +)
    }

    // MARK: Accounts

    func ensureAccount(bank: String?, last4: String?, cardType: String?, balance: Double?, at date: Date) -> String? {
        if bank == nil && last4 == nil { return nil }
        var index: Int?
        if let last4 {
            index = accounts.firstIndex { $0.last4 == last4 && (bank == nil || $0.bank == bank || $0.bank == "other") }
        } else if let bank {
            index = accounts.firstIndex { $0.bank == bank && $0.last4 == nil }
        }
        if index == nil {
            let bankID = bank ?? "other"
            let info = Banks.info(bankID)
            let type: AccountType = cardType == "credit" ? .credit : (info.isWallet ? .wallet : .debit)
            let name = last4.map { "\(Lang.isArabic ? info.nameAR : info.nameEN) ••\($0)" } ?? (Lang.isArabic ? info.nameAR : info.nameEN)
            accounts.append(Account(id: "\(bankID)-\(last4 ?? "main")-\(UUID().uuidString.prefix(4))", bank: bankID, last4: last4,
                                    name: name, type: type))
            index = accounts.count - 1
        }
        guard let i = index else { return nil }
        if let bank, accounts[i].bank == "other" {
            accounts[i].bank = bank
            let info = Banks.info(bank)
            if let l = accounts[i].last4 { accounts[i].name = "\(Lang.isArabic ? info.nameAR : info.nameEN) ••\(l)" }
        }
        if cardType == "credit" { accounts[i].type = .credit }
        if let balance, (accounts[i].balanceDate ?? .distantPast) <= date {
            accounts[i].balance = balance
            accounts[i].balanceDate = date
        }
        return accounts[i].id
    }

    // MARK: SMS intake

    @discardableResult
    func ingestSMS(text: String, sender: String?, receivedAt: Date = Date(), realtime: Bool, notify: Bool = true) -> IngestResult {
        let clean = text.trimmed
        guard !clean.isEmpty else { return IngestResult(status: .ignored, transaction: nil, reason: .notTransaction) }
        switch SMSParser.parse(clean, sender: sender, reference: receivedAt) {
        case .ignored(let reason):
            return IngestResult(status: .ignored, transaction: nil, reason: reason)
        case .unrecognized:
            if !inbox.contains(where: { $0.text == clean }) {
                inbox.insert(InboxItem(text: clean, sender: sender, date: receivedAt, reason: "unrecognized"), at: 0)
                if inbox.count > 100 { inbox.removeLast(inbox.count - 100) }
                saveNow()
                if notify && realtime { Notifier.unreadable() }
            }
            return IngestResult(status: .unrecognized, transaction: nil, reason: nil)
        case .transaction(let p):
            var date = p.date ?? receivedAt
            if realtime {
                // The message just arrived: trust the clock unless the SMS time is clearly a few minutes earlier.
                if abs(date.timeIntervalSince(receivedAt)) > 12 * 3600 || date > receivedAt { date = receivedAt }
            }
            let accountID = ensureAccount(bank: p.bank, last4: p.last4, cardType: p.cardType, balance: p.balance, at: date)
            var tx = makeTransaction(from: p, text: clean, date: date, accountID: accountID)
            if let dup = duplicateIndex(of: tx) {
                // Same payment from Wallet + SMS: keep one, enrich it.
                if transactions[dup].source == .wallet && tx.source == .sms {
                    transactions[dup].accountID = transactions[dup].accountID ?? tx.accountID
                    transactions[dup].smsText = clean
                    transactions[dup].balanceAfter = tx.balanceAfter
                    if transactions[dup].merchant.isEmpty { transactions[dup].merchant = tx.merchant }
                    changed()
                }
                return IngestResult(status: .duplicate, transaction: transactions[dup], reason: nil)
            }
            pairInternalTransfer(&tx)
            matchCommitment(&tx)
            return add(tx, notify: notify && realtime)
        }
    }

    func makeTransaction(from p: ParsedSMS, text: String, date: Date, accountID: String?) -> Transaction {
        var categoryID = Categorizer.category(kind: p.kind, counterparty: p.counterparty, text: text)
        var merchant: String
        switch p.kind {
        case .transferIn, .transferOut, .salary, .deposit, .ownTransfer:
            merchant = p.counterparty.map { Categorizer.displayName($0) } ?? ""
        case .walletTopUp:
            if let cp = p.counterparty, let rule = Categorizer.brand(for: cp), let name = rule.display {
                merchant = T("تحويل إلى \(name)", "To \(name)")
            } else if let cp = p.counterparty {
                merchant = T("شحن من \(cp)", "Top-up from \(cp)")
            } else {
                merchant = ""
            }
        default:
            merchant = Categorizer.displayName(p.counterparty)
            if merchant.isEmpty && p.applePay { merchant = "Apple Pay" }
        }
        var excluded = false
        let key = Categorizer.merchantKey(p.counterparty)
        if !key.isEmpty, let rule = rules[key] {
            if let c = rule.categoryID { categoryID = c }
            if let r = rule.rename, !r.isEmpty { merchant = r }
            excluded = rule.exclude ?? false
        }
        // Transfers to or from yourself (by your name in the SMS).
        if (p.kind == .transferIn || p.kind == .transferOut), !settings.myName.trimmed.isEmpty, let cp = p.counterparty {
            let me = SMSParser.fold(settings.myName).components(separatedBy: " ").filter { $0.count > 2 }
            let them = SMSParser.fold(cp)
            if let first = me.first, them.contains(first), me.count < 2 || them.contains(me[1]) {
                categoryID = Cat.internalMove
            }
        }
        return Transaction(date: date, amount: p.amount.cents, kind: p.kind, categoryID: categoryID, merchant: merchant,
                           rawMerchant: p.counterparty, accountID: accountID, note: nil, source: .sms, smsText: text,
                           balanceAfter: p.balance, fee: p.fee, originalAmount: p.originalAmount,
                           originalCurrency: p.originalCurrency, excluded: excluded)
    }

    func duplicateIndex(of tx: Transaction) -> Int? {
        transactions.firstIndex { o in
            guard abs(o.amount - tx.amount) < 0.01 else { return false }
            let dt = abs(o.date.timeIntervalSince(tx.date))
            if let a = o.smsText, let b = tx.smsText, a == b, dt < 15 * 60 { return true }
            if o.source != tx.source && (o.source == .wallet || tx.source == .wallet) && dt < 5 * 60 { return true }
            // Some banks send the same alert twice (Arabic + English) seconds apart.
            if o.source == .sms && tx.source == .sms && dt < 120 && o.kind.flow == tx.kind.flow
                && (o.accountID == tx.accountID || o.accountID == nil || tx.accountID == nil)
                && o.smsText != tx.smsText {
                return Categorizer.merchantKey(o.rawMerchant) == Categorizer.merchantKey(tx.rawMerchant)
                    || o.rawMerchant == nil || tx.rawMerchant == nil
            }
            return false
        }
    }

    /// Money that left one of your accounts and arrived in another within 30 minutes is not spending.
    func pairInternalTransfer(_ tx: inout Transaction) {
        let outgoing: Set<TxKind> = [.transferOut, .walletTopUp, .ownTransfer]
        let incoming: Set<TxKind> = [.transferIn, .deposit, .walletTopUp, .ownTransfer]
        guard outgoing.contains(tx.kind) || incoming.contains(tx.kind) else { return }
        let wantIncoming = outgoing.contains(tx.kind) && tx.kind != .walletTopUp
        for i in transactions.indices {
            let o = transactions[i]
            guard abs(o.amount - tx.amount) < 0.01, abs(o.date.timeIntervalSince(tx.date)) < 30 * 60,
                  o.accountID != tx.accountID || o.accountID == nil else { continue }
            let match = wantIncoming ? incoming.contains(o.kind) : outgoing.contains(o.kind)
            if match && o.id != tx.id && (o.kind != tx.kind || tx.kind == .walletTopUp) {
                transactions[i].categoryID = Cat.internalMove
                tx.categoryID = Cat.internalMove
                return
            }
        }
    }

    func matchCommitment(_ tx: inout Transaction) {
        guard tx.flow == .expense else { return }
        let hay = SMSParser.fold(tx.merchant + " " + (tx.rawMerchant ?? ""))
        for i in commitments.indices where commitments[i].active {
            let c = commitments[i]
            let keyword = SMSParser.fold((c.matchKeyword?.trimmed.isEmpty == false ? c.matchKeyword! : c.name).trimmed)
            guard keyword.count >= 2, hay.contains(keyword) else { continue }
            guard abs(tx.amount - c.amount) <= max(5, c.amount * 0.25) else { continue }
            let window = c.frequency == .weekly ? 3 : 12
            guard abs(Engine.days(from: c.nextDue, to: tx.date)) <= window else { continue }
            tx.commitmentID = c.id
            markPaid(index: i, on: tx.date)
            return
        }
    }

    func markPaid(index i: Int, on date: Date) {
        commitments[i].lastPaid = date
        commitments[i].nextDue = Engine.advance(commitments[i].nextDue, by: commitments[i].frequency)
        if let total = commitments[i].installmentsTotal {
            commitments[i].installmentsPaid += 1
            if commitments[i].installmentsPaid >= total { commitments[i].active = false }
        }
    }

    // MARK: Adding and editing

    @discardableResult
    func add(_ tx: Transaction, notify: Bool) -> IngestResult {
        let before = cycleInfo()
        let index = transactions.firstIndex { $0.date < tx.date } ?? transactions.count
        transactions.insert(tx, at: index)
        saveNow()
        if notify && !demoMode {
            Notifier.transactionAlert(tx, before: before, after: cycleInfo(), store: self)
        }
        changed()
        return IngestResult(status: .added, transaction: tx, reason: nil)
    }

    func addManual(amount: Double, income: Bool, categoryID: String, merchant: String, date: Date,
                   accountID: String?, note: String?) {
        let kind: TxKind = income ? (categoryID == Cat.salary ? .salary : .otherIn) : .otherOut
        var tx = Transaction(date: date, amount: amount.cents, kind: kind, categoryID: categoryID, merchant: merchant.trimmed,
                             rawMerchant: merchant.trimmed, accountID: accountID, note: note, source: .manual)
        matchCommitment(&tx)
        add(tx, notify: false)
    }

    /// From an Apple Pay "Wallet" automation (merchant + amount, no SMS).
    func addFromWallet(amount: Double, merchant: String, card: String?) -> IngestResult {
        let name = Categorizer.displayName(merchant)
        let category = Categorizer.category(kind: .purchase, counterparty: merchant, text: merchant)
        var tx = Transaction(date: Date(), amount: amount.cents, kind: .purchase, categoryID: category,
                             merchant: name.isEmpty ? merchant : name, rawMerchant: merchant, accountID: nil, note: card,
                             source: .wallet)
        let key = Categorizer.merchantKey(merchant)
        if let rule = rules[key] {
            if let c = rule.categoryID { tx.categoryID = c }
            if let r = rule.rename { tx.merchant = r }
            tx.excluded = rule.exclude ?? false
        }
        if let dup = duplicateIndex(of: tx) {
            return IngestResult(status: .duplicate, transaction: transactions[dup], reason: nil)
        }
        matchCommitment(&tx)
        return add(tx, notify: true)
    }

    func update(_ tx: Transaction) {
        guard let i = transactions.firstIndex(where: { $0.id == tx.id }) else { return }
        transactions[i] = tx
        transactions.sort { $0.date > $1.date }
        changed()
    }

    func delete(_ id: UUID) {
        transactions.removeAll { $0.id == id }
        changed()
    }

    /// Changes a transaction's category; optionally remembers it for the merchant and fixes past ones.
    func setCategory(_ tx: Transaction, to categoryID: String, rememberForMerchant: Bool) {
        var t = tx
        t.categoryID = categoryID
        if let i = transactions.firstIndex(where: { $0.id == tx.id }) { transactions[i] = t }
        if rememberForMerchant {
            let key = Categorizer.merchantKey(tx.rawMerchant ?? tx.merchant)
            if !key.isEmpty {
                var rule = rules[key] ?? MerchantRule(key: key)
                rule.categoryID = categoryID
                rules[key] = rule
                for i in transactions.indices where Categorizer.merchantKey(transactions[i].rawMerchant ?? transactions[i].merchant) == key {
                    if transactions[i].flow != .income { transactions[i].categoryID = categoryID }
                }
            }
        }
        changed()
    }

    func renameMerchant(_ tx: Transaction, to name: String, everywhere: Bool) {
        let clean = name.trimmed
        if let i = transactions.firstIndex(where: { $0.id == tx.id }) { transactions[i].merchant = clean }
        if everywhere {
            let key = Categorizer.merchantKey(tx.rawMerchant ?? tx.merchant)
            if !key.isEmpty {
                var rule = rules[key] ?? MerchantRule(key: key)
                rule.rename = clean
                rules[key] = rule
                for i in transactions.indices where Categorizer.merchantKey(transactions[i].rawMerchant ?? transactions[i].merchant) == key {
                    transactions[i].merchant = clean
                }
            }
        }
        changed()
    }

    // MARK: Commitments, goals, debts

    func upsert(_ c: Commitment) {
        if let i = commitments.firstIndex(where: { $0.id == c.id }) { commitments[i] = c } else { commitments.append(c) }
        changed()
    }

    func deleteCommitment(_ id: UUID) {
        commitments.removeAll { $0.id == id }
        for i in transactions.indices where transactions[i].commitmentID == id { transactions[i].commitmentID = nil }
        changed()
    }

    func markCommitmentPaid(_ id: UUID) {
        guard let i = commitments.firstIndex(where: { $0.id == id }) else { return }
        markPaid(index: i, on: Date())
        changed()
    }

    func link(_ tx: Transaction, to commitmentID: UUID?) {
        guard let i = transactions.firstIndex(where: { $0.id == tx.id }) else { return }
        transactions[i].commitmentID = commitmentID
        if let commitmentID, let c = commitments.firstIndex(where: { $0.id == commitmentID }),
           abs(Engine.days(from: commitments[c].nextDue, to: tx.date)) <= 20 {
            markPaid(index: c, on: tx.date)
        }
        changed()
    }

    func upsert(_ g: Goal) {
        if let i = goals.firstIndex(where: { $0.id == g.id }) { goals[i] = g } else { goals.append(g) }
        changed(reschedule: false)
    }

    func addToGoal(_ id: UUID, amount: Double) {
        guard let i = goals.firstIndex(where: { $0.id == id }) else { return }
        goals[i].saved = max(0, goals[i].saved + amount)
        goals[i].entries.append(GoalEntry(date: Date(), amount: amount))
        changed(reschedule: false)
    }

    func deleteGoal(_ id: UUID) {
        goals.removeAll { $0.id == id }
        changed(reschedule: false)
    }

    func upsert(_ d: Debt) {
        if let i = debts.firstIndex(where: { $0.id == d.id }) { debts[i] = d } else { debts.append(d) }
        changed(reschedule: false)
    }

    func deleteDebt(_ id: UUID) {
        debts.removeAll { $0.id == id }
        changed(reschedule: false)
    }

    // MARK: Inbox

    func dismissInbox(_ id: UUID) {
        inbox.removeAll { $0.id == id }
        changed(reschedule: false)
    }

    // MARK: Budget suggestion

    var monthlyCommitments: Double {
        commitments.filter(\.active).reduce(0) { $0 + Engine.monthlyCost($1) }
    }

    var monthlyGoalPlan: Double {
        goals.compactMap(\.monthlyPlan).reduce(0, +)
    }

    var suggestedBudget: Double? {
        guard settings.expectedIncome > 0 else { return nil }
        return max(0, settings.expectedIncome - monthlyCommitments - max(settings.savingsTarget, monthlyGoalPlan))
    }

    // MARK: Data management

    func eraseAll() {
        apply(SavedData())
        settings.onboarded = true
        saveNow()
        changed()
    }

    func csv() -> String {
        var rows = ["date,amount,direction,merchant,category,account,note,source"]
        let f = ISO8601DateFormatter()
        f.timeZone = .current
        for t in transactions.sorted(by: { $0.date < $1.date }) {
            let dir: String
            switch t.flow {
            case .expense: dir = "out"
            case .income: dir = "in"
            case .refund: dir = "refund"
            case .internalTransfer: dir = "internal"
            }
            let cat = Lang.isArabic ? category(t.categoryID).nameAR : category(t.categoryID).nameEN
            let fields = [f.string(from: t.date), String(format: "%.2f", t.amount), dir, t.title, cat,
                          account(t.accountID)?.name ?? "", t.note ?? "", t.source.rawValue]
            rows.append(fields.map { "\"" + $0.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }.joined(separator: ","))
        }
        return rows.joined(separator: "\n")
    }
}

extension JSONEncoder {
    static var rased: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.sortedKeys]
        return e
    }
}

extension JSONDecoder {
    static var rased: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}
