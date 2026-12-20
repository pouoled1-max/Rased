import Foundation

/// Realistic sample data: used for CI screenshots and the "Fill with demo data" button.
enum DemoData {
    struct RNG {
        var state: UInt64
        mutating func next() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double((state >> 33) % 1_000_000) / 1_000_000
        }
        mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
        mutating func int(_ a: Int, _ b: Int) -> Int { a + Int(Double(b - a + 1) * next()) % (b - a + 1) }
        mutating func pick<T>(_ list: [T]) -> T { list[min(list.count - 1, Int(next() * Double(list.count)))] }
        mutating func chance(_ p: Double) -> Bool { next() < p }
    }

    static func load(into store: Store, screen: String) {
        store.demoMode = true
        var s = Settings()
        s.language = Screenshot.english ? .en : .ar
        Lang.current = s.language
        store.apply(build(settings: s))
        store.settings.onboarded = true
        if screen == "inbox" || screen == "home-inbox" {
            store.inbox = [InboxItem(text: "تم تحويل مبلغ 150.00 ريال إلى المحفظة رقم 5512 بنجاح عبر خدمة سريع", sender: nil,
                                     date: Date().addingTimeInterval(-3600 * 5), reason: "unrecognized")]
        }
    }

    static func fill(_ store: Store) {
        var s = store.settings
        s.onboarded = true
        let data = build(settings: s)
        store.transactions = (store.transactions + data.transactions).sorted { $0.date > $1.date }
        for a in data.accounts where !store.accounts.contains(where: { $0.id == a.id }) { store.accounts.append(a) }
        store.commitments += data.commitments
        store.goals += data.goals
        store.debts += data.debts
        for c in data.categories {
            if let i = store.categories.firstIndex(where: { $0.id == c.id }), store.categories[i].budget == nil { store.categories[i].budget = c.budget }
        }
        store.saveNow()
        store.changed()
    }

    static func build(settings base: Settings) -> SavedData {
        var rng = RNG(state: 20261221)
        let cal = Engine.calendar
        let now = Date()
        let today = cal.startOfDay(for: now)
        var settings = base
        settings.payday = 27
        settings.monthlyBudget = 3000
        settings.expectedIncome = 5500
        settings.savingsTarget = 600
        if settings.myName.isEmpty { settings.myName = Lang.isArabic ? "عبدالرحمن" : "Abdulrahman" }

        let rajhi = Account(id: "rajhi-5848-demo", bank: "rajhi", last4: "5848", name: Lang.isArabic ? "الراجحي ••5848" : "Al Rajhi ••5848",
                            type: .debit, balance: 3240.75, balanceDate: now.addingTimeInterval(-3600 * 3))
        let stc = Account(id: "stcbank-8123-demo", bank: "stcbank", last4: "8123", name: "STC Bank ••8123", type: .wallet,
                          balance: 412.30, balanceDate: now.addingTimeInterval(-86400))
        let barq = Account(id: "barq-4130-demo", bank: "barq", last4: "4130", name: Lang.isArabic ? "برق ••4130" : "Barq ••4130", type: .wallet,
                           balance: 63.51, balanceDate: now.addingTimeInterval(-86400 * 2))
        let snb = Account(id: "snb-4411-demo", bank: "snb", last4: "4411", name: Lang.isArabic ? "الأهلي ائتمانية ••4411" : "SNB credit ••4411",
                          type: .credit)
        let accounts = [rajhi, stc, barq, snb]

        var txs: [Transaction] = []
        func add(_ day: Date, _ hour: Double, _ amount: Double, _ kind: TxKind, _ merchant: String, _ cat: String? = nil,
                 account: Account? = nil, commitment: UUID? = nil) {
            let acc = account ?? rajhi
            let date = day.addingTimeInterval(hour * 3600)
            guard date <= now else { return }
            let category = cat ?? Categorizer.category(kind: kind, counterparty: merchant, text: merchant)
            let display = (kind == .salary) ? "" : Categorizer.displayName(merchant)
            txs.append(Transaction(date: date, amount: amount.cents, kind: kind, categoryID: category, merchant: display,
                                   rawMerchant: merchant, accountID: acc.id, note: nil, source: .sms, smsText: nil,
                                   commitmentID: commitment))
        }

        let netflix = Commitment(name: "Netflix", amount: 39.99, categoryID: Cat.subscriptions, type: .subscription, frequency: .monthly,
                                 nextDue: nextDay(12, after: today), matchKeyword: "NETFLIX")
        let stcBill = Commitment(name: Lang.isArabic ? "فاتورة STC" : "STC bill", amount: 230, categoryID: Cat.telecom, type: .bill, frequency: .monthly,
                                 nextDue: nextDay(cal.component(.day, from: today) + 1 > 28 ? 1 : cal.component(.day, from: today) + 1, after: today), matchKeyword: "STC")
        let gym = Commitment(name: "Fitness Time", amount: 299, categoryID: Cat.sports, type: .subscription, frequency: .monthly,
                             nextDue: nextDay(1, after: today), matchKeyword: "FITNESS TIME")
        let tabby = Commitment(name: Lang.isArabic ? "تابي · جوال" : "Tabby · phone", amount: 312.5, categoryID: Cat.loans, type: .installment,
                               frequency: .monthly, nextDue: nextDay(cal.component(.day, from: today) + 4 > 28 ? 3 : cal.component(.day, from: today) + 4, after: today),
                               matchKeyword: "TABBY", installmentsTotal: 4, installmentsPaid: 2)
        let icloud = Commitment(name: "iCloud+", amount: 10.99, categoryID: Cat.subscriptions, type: .subscription, frequency: .monthly,
                                nextDue: nextDay(20, after: today), matchKeyword: "APPLE.COM")
        let commitments = [stcBill, tabby, netflix, icloud, gym]

        for back in stride(from: 100, through: 0, by: -1) {
            guard let day = cal.date(byAdding: .day, value: -back, to: today) else { continue }
            let dom = cal.component(.day, from: day)
            let weekday = cal.component(.weekday, from: day)
            let weekend = weekday == 5 || weekday == 6 || weekday == 7

            if dom == 27 { add(day, 6.2, 5500, .salary, "", Cat.salary) }
            if dom == 12 && back > 0 { add(day, 4, 39.99, .onlinePurchase, "NETFLIX.COM", account: snb, commitment: back > 25 ? netflix.id : nil) }
            if dom == 20 && back > 0 { add(day, 3, 10.99, .onlinePurchase, "APPLE.COM/BILL", account: snb, commitment: icloud.id) }
            if dom == 1 && back > 0 { add(day, 9, 299, .purchase, "FITNESS TIME OLAYA", account: rajhi, commitment: gym.id) }

            if back == 0 {
                add(day, 7.9, 18, .purchase, "HALF MILLION")
                add(day, 1.1, 20, .purchase, "JAHEZ", account: stc)
                continue
            }
            if rng.chance(0.72) { add(day, rng.range(7, 10.5), rng.pick([14, 16, 18, 21, 23, 25]), .purchase, rng.pick(["HALF MILLION", "BARNS", "DR.CAFE COFFEE", "STARBUCKS"])) }
            if rng.chance(weekend ? 0.7 : 0.42) { add(day, rng.range(12.5, 15), rng.range(22, 68), .purchase, rng.pick(["ALBAIK", "KUDU", "MCDONALDS", "SHAWARMER", "AL ROMANSIAH", "MAESTRO PIZZA"])) }
            if rng.chance(weekend ? 0.45 : 0.18) { add(day, rng.range(20, 23.5), rng.range(45, 130), .onlinePurchase, rng.pick(["HUNGERSTATION", "JAHEZ", "KEETA"]), account: stc) }
            if weekday == 2 || weekday == 5 { if rng.chance(0.75) { add(day, rng.range(17, 22), rng.range(70, 320), .purchase, rng.pick(["PANDA", "TAMIMI MARKETS", "DANUBE", "OTHAIM"])) } }
            if weekday == 1 && rng.chance(0.85) { add(day, rng.range(16, 21), rng.pick([60, 75, 90, 100]), .purchase, rng.pick(["ALDREES 4512", "SASCO 118", "NAFT STATION"])) }
            if rng.chance(0.12) { add(day, rng.range(10, 23), rng.range(25, 70), .purchase, rng.pick(["UBER", "CAREEM"])) }
            if rng.chance(0.13) { add(day, rng.range(16, 23), rng.range(60, 420), .onlinePurchase, rng.pick(["AMAZON SA", "NOON", "SHEIN", "JARIR BOOKSTORE", "NAMSHI"]), account: rng.chance(0.5) ? snb : rajhi) }
            if rng.chance(0.05) { add(day, rng.range(17, 22), rng.range(35, 90), .purchase, rng.pick(["NAHDI PHARMACY", "AL-DAWAA"])) }
            if rng.chance(0.04) { add(day, rng.range(18, 23), rng.range(30, 120), .purchase, rng.pick(["VOX CINEMAS", "PLAYSTATION NETWORK", "BOULEVARD WORLD"])) }
            if rng.chance(0.045) { add(day, rng.range(18, 22), rng.range(35, 80), .purchase, rng.pick(["BARBER SHOP", "ARABIAN OUD"])) }
            if rng.chance(0.03) { add(day, rng.range(9, 13), Double(rng.pick([100, 150, 200])), .transferOut, rng.pick(["Fahad", "Saad", "Mohammed"]), Cat.transfers) }
            if rng.chance(0.025) { add(day, rng.range(10, 20), 200, .withdrawal, "ATM", Cat.cash) }
            if back % 9 == 0 { add(day, 18.5, 50, .walletTopUp, "BARQ", Cat.internalMove) }
            if dom == 15 && back > 3 { add(day, 8, 312.5, .purchase, "TABBY", account: rajhi, commitment: tabby.id) }
            if dom == 3 && back > 2 { add(day, 10, 230, .bill, "STC", Cat.telecom, account: rajhi, commitment: stcBill.id) }
        }
        if let d = cal.date(byAdding: .day, value: -6, to: today) { add(d, 15, 89, .refund, "NOON", Cat.refund) }
        if let d = cal.date(byAdding: .day, value: -40, to: today) { add(d, 13, 700, .transferIn, "Abu Fahad", Cat.transferIn) }

        var categories = BuiltIn.categories
        let budgets: [String: Double] = [Cat.food: 700, Cat.delivery: 450, Cat.coffee: 380, Cat.online: 500, Cat.groceries: 900]
        for i in categories.indices { if let b = budgets[categories[i].id] { categories[i].budget = b } }

        let goals = [
            Goal(name: Lang.isArabic ? "سيارة جديدة" : "New car", symbol: "car.fill", colorHex: "#3B82F6", target: 30000, saved: 8400,
                 deadline: cal.date(byAdding: .month, value: 14, to: today), monthlyPlan: 1500),
            Goal(name: Lang.isArabic ? "سفرة الصيف" : "Summer trip", symbol: "airplane", colorHex: "#F59E0B", target: 6000, saved: 2150,
                 deadline: cal.date(byAdding: .month, value: 6, to: today), monthlyPlan: nil),
            Goal(name: Lang.isArabic ? "صندوق طوارئ" : "Emergency fund", symbol: "shield.fill", colorHex: "#10B981", target: 10000, saved: 3500),
        ]
        let debts = [
            Debt(person: Lang.isArabic ? "فهد" : "Fahad", amount: 300, direction: .lent, date: today.addingTimeInterval(-86400 * 9),
                 due: today.addingTimeInterval(86400 * 5)),
            Debt(person: Lang.isArabic ? "سعود" : "Saud", amount: 500, paid: 200, direction: .lent, date: today.addingTimeInterval(-86400 * 30)),
            Debt(person: Lang.isArabic ? "أخوي محمد" : "Mohammed", amount: 150, direction: .borrowed, date: today.addingTimeInterval(-86400 * 3)),
        ]
        return SavedData(transactions: txs.sorted { $0.date > $1.date }, accounts: accounts, categories: categories,
                         commitments: commitments, goals: goals, debts: debts, rules: [:], inbox: [], settings: settings)
    }

    static func nextDay(_ day: Int, after date: Date) -> Date {
        let cal = Engine.calendar
        var comps = cal.dateComponents([.year, .month], from: date)
        comps.day = max(1, min(28, day))
        var d = cal.date(from: comps) ?? date
        if d < cal.startOfDay(for: date) { d = cal.date(byAdding: .month, value: 1, to: d) ?? d }
        return d
    }
}
