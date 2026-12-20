import Foundation

// MARK: - Settings

enum AppLanguage: String, Codable, CaseIterable { case ar, en }
enum AppAppearance: String, Codable, CaseIterable { case system, light, dark }

struct Settings: Codable, Equatable {
    var language: AppLanguage = .ar
    var appearance: AppAppearance = .system
    var payday: Int = 27
    var monthlyBudget: Double = 3000
    var expectedIncome: Double = 0
    var savingsTarget: Double = 0
    var myName: String = ""
    var morningEnabled = true
    var morningHour = 8
    var morningMinute = 0
    var eveningEnabled = true
    var eveningHour = 21
    var eveningMinute = 30
    var weeklyEnabled = true
    var perTransactionAlerts = true
    var budgetAlerts = true
    var billReminders = true
    var faceID = false
    var hideAmounts = false
    var onboarded = false
    var carryOver = true

    init() {}

    // Tolerant decoding: new settings get their defaults when reading an older file.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Settings.defaults
        language = (try? c.decodeIfPresent(AppLanguage.self, forKey: .language)) ?? d.language
        appearance = (try? c.decodeIfPresent(AppAppearance.self, forKey: .appearance)) ?? d.appearance
        payday = (try? c.decodeIfPresent(Int.self, forKey: .payday)) ?? d.payday
        monthlyBudget = (try? c.decodeIfPresent(Double.self, forKey: .monthlyBudget)) ?? d.monthlyBudget
        expectedIncome = (try? c.decodeIfPresent(Double.self, forKey: .expectedIncome)) ?? d.expectedIncome
        savingsTarget = (try? c.decodeIfPresent(Double.self, forKey: .savingsTarget)) ?? d.savingsTarget
        myName = (try? c.decodeIfPresent(String.self, forKey: .myName)) ?? d.myName
        morningEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .morningEnabled)) ?? d.morningEnabled
        morningHour = (try? c.decodeIfPresent(Int.self, forKey: .morningHour)) ?? d.morningHour
        morningMinute = (try? c.decodeIfPresent(Int.self, forKey: .morningMinute)) ?? d.morningMinute
        eveningEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .eveningEnabled)) ?? d.eveningEnabled
        eveningHour = (try? c.decodeIfPresent(Int.self, forKey: .eveningHour)) ?? d.eveningHour
        eveningMinute = (try? c.decodeIfPresent(Int.self, forKey: .eveningMinute)) ?? d.eveningMinute
        weeklyEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .weeklyEnabled)) ?? d.weeklyEnabled
        perTransactionAlerts = (try? c.decodeIfPresent(Bool.self, forKey: .perTransactionAlerts)) ?? d.perTransactionAlerts
        budgetAlerts = (try? c.decodeIfPresent(Bool.self, forKey: .budgetAlerts)) ?? d.budgetAlerts
        billReminders = (try? c.decodeIfPresent(Bool.self, forKey: .billReminders)) ?? d.billReminders
        faceID = (try? c.decodeIfPresent(Bool.self, forKey: .faceID)) ?? d.faceID
        hideAmounts = (try? c.decodeIfPresent(Bool.self, forKey: .hideAmounts)) ?? d.hideAmounts
        onboarded = (try? c.decodeIfPresent(Bool.self, forKey: .onboarded)) ?? d.onboarded
        carryOver = (try? c.decodeIfPresent(Bool.self, forKey: .carryOver)) ?? d.carryOver
    }

    static let defaults = Settings()
}

// MARK: - Transactions

enum TxSource: String, Codable { case sms, manual, wallet, demo }

struct Transaction: Codable, Identifiable, Hashable {
    var id = UUID()
    var date: Date
    var amount: Double
    var kind: TxKind
    var categoryID: String
    var merchant: String
    var rawMerchant: String?
    var accountID: String?
    var note: String?
    var source: TxSource
    var smsText: String?
    var balanceAfter: Double?
    var fee: Double?
    var originalAmount: Double?
    var originalCurrency: String?
    var excluded: Bool = false
    var commitmentID: UUID?
    var createdAt: Date = Date()

    var flow: Flow {
        if categoryID == Cat.internalMove { return .internalTransfer }
        return kind.flow
    }

    var isSpending: Bool { flow == .expense && !excluded }
    var isIncome: Bool { flow == .income && !excluded }

    /// Signed effect on spending: purchases count up, refunds count down.
    var spendValue: Double {
        if excluded { return 0 }
        switch flow {
        case .expense: return amount + (fee ?? 0)
        case .refund: return -amount
        default: return 0
        }
    }
}

// MARK: - Accounts

enum AccountType: String, Codable, CaseIterable { case debit, credit, wallet, cash }

struct Account: Codable, Identifiable, Hashable {
    var id: String
    var bank: String
    var last4: String?
    var name: String
    var type: AccountType
    var balance: Double?
    var balanceDate: Date?
    var hidden: Bool = false
    var includeInBudget: Bool = true
}

// MARK: - Categories

enum CategoryKind: String, Codable { case spending, income, internalMove }

struct Category: Codable, Identifiable, Hashable {
    var id: String
    var nameAR: String
    var nameEN: String
    var symbol: String
    var colorHex: String
    var kind: CategoryKind
    var budget: Double?
    var builtIn: Bool = true
    var hidden: Bool = false
}

// MARK: - Commitments

enum CommitmentType: String, Codable, CaseIterable { case bill, subscription, installment, rent, loan, family, other }
enum Frequency: String, Codable, CaseIterable { case weekly, monthly, quarterly, yearly }

struct Commitment: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var amount: Double
    var categoryID: String
    var type: CommitmentType
    var frequency: Frequency
    var nextDue: Date
    var matchKeyword: String?
    var installmentsTotal: Int?
    var installmentsPaid: Int = 0
    var remind: Bool = true
    var active: Bool = true
    var lastPaid: Date?
    var note: String?
}

// MARK: - Goals and debts

struct GoalEntry: Codable, Hashable, Identifiable {
    var id = UUID()
    var date: Date
    var amount: Double
}

struct Goal: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var symbol: String
    var colorHex: String
    var target: Double
    var saved: Double
    var deadline: Date?
    var monthlyPlan: Double?
    var entries: [GoalEntry] = []
    var createdAt = Date()
}

enum DebtDirection: String, Codable, CaseIterable { case lent, borrowed }

struct Debt: Codable, Identifiable, Hashable {
    var id = UUID()
    var person: String
    var amount: Double
    var paid: Double = 0
    var direction: DebtDirection
    var date: Date
    var due: Date?
    var note: String?
    var settled: Bool = false

    var remaining: Double { max(0, amount - paid) }
}

// MARK: - Rules and inbox

struct MerchantRule: Codable, Hashable {
    var key: String
    var categoryID: String?
    var rename: String?
    var exclude: Bool?
}

struct InboxItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var text: String
    var sender: String?
    var date: Date
    var reason: String
}

// MARK: - Saved file

struct SavedData: Codable {
    var version: Int = 1
    var transactions: [Transaction] = []
    var accounts: [Account] = []
    var categories: [Category] = []
    var commitments: [Commitment] = []
    var goals: [Goal] = []
    var debts: [Debt] = []
    var rules: [String: MerchantRule] = [:]
    var inbox: [InboxItem] = []
    var settings = Settings()
    var alertsSent: [String] = []
}

// MARK: - Built-in categories

enum BuiltIn {
    static let categories: [Category] = [
        Category(id: Cat.food, nameAR: "مطاعم", nameEN: "Restaurants", symbol: "fork.knife", colorHex: "#F97316", kind: .spending),
        Category(id: Cat.coffee, nameAR: "قهوة", nameEN: "Coffee", symbol: "cup.and.saucer.fill", colorHex: "#A16207", kind: .spending),
        Category(id: Cat.delivery, nameAR: "توصيل", nameEN: "Delivery", symbol: "bicycle", colorHex: "#EF4444", kind: .spending),
        Category(id: Cat.groceries, nameAR: "بقالة وسوبرماركت", nameEN: "Groceries", symbol: "cart.fill", colorHex: "#22C55E", kind: .spending),
        Category(id: Cat.fuel, nameAR: "بنزين", nameEN: "Fuel", symbol: "fuelpump.fill", colorHex: "#0EA5E9", kind: .spending),
        Category(id: Cat.transport, nameAR: "مواصلات", nameEN: "Transport", symbol: "car.fill", colorHex: "#6366F1", kind: .spending),
        Category(id: Cat.car, nameAR: "السيارة", nameEN: "Car", symbol: "wrench.and.screwdriver.fill", colorHex: "#64748B", kind: .spending),
        Category(id: Cat.shopping, nameAR: "تسوق", nameEN: "Shopping", symbol: "bag.fill", colorHex: "#EC4899", kind: .spending),
        Category(id: Cat.online, nameAR: "تسوق أونلاين", nameEN: "Online shopping", symbol: "shippingbox.fill", colorHex: "#D946EF", kind: .spending),
        Category(id: Cat.home, nameAR: "البيت", nameEN: "Home", symbol: "house.fill", colorHex: "#14B8A6", kind: .spending),
        Category(id: Cat.bills, nameAR: "فواتير", nameEN: "Bills", symbol: "bolt.fill", colorHex: "#EAB308", kind: .spending),
        Category(id: Cat.telecom, nameAR: "اتصالات وإنترنت", nameEN: "Phone & internet", symbol: "antenna.radiowaves.left.and.right", colorHex: "#8B5CF6", kind: .spending),
        Category(id: Cat.subscriptions, nameAR: "اشتراكات", nameEN: "Subscriptions", symbol: "play.rectangle.fill", colorHex: "#E11D48", kind: .spending),
        Category(id: Cat.health, nameAR: "صحة وصيدلية", nameEN: "Health", symbol: "cross.case.fill", colorHex: "#10B981", kind: .spending),
        Category(id: Cat.sports, nameAR: "رياضة", nameEN: "Sports", symbol: "figure.run", colorHex: "#84CC16", kind: .spending),
        Category(id: Cat.personal, nameAR: "عناية شخصية", nameEN: "Personal care", symbol: "scissors", colorHex: "#F472B6", kind: .spending),
        Category(id: Cat.education, nameAR: "تعليم", nameEN: "Education", symbol: "book.fill", colorHex: "#3B82F6", kind: .spending),
        Category(id: Cat.entertainment, nameAR: "ترفيه وألعاب", nameEN: "Fun & games", symbol: "gamecontroller.fill", colorHex: "#A855F7", kind: .spending),
        Category(id: Cat.travel, nameAR: "سفر", nameEN: "Travel", symbol: "airplane", colorHex: "#06B6D4", kind: .spending),
        Category(id: Cat.government, nameAR: "حكومي ومخالفات", nameEN: "Government", symbol: "building.columns.fill", colorHex: "#78716C", kind: .spending),
        Category(id: Cat.family, nameAR: "العائلة", nameEN: "Family", symbol: "person.2.fill", colorHex: "#F59E0B", kind: .spending),
        Category(id: Cat.gifts, nameAR: "هدايا", nameEN: "Gifts", symbol: "gift.fill", colorHex: "#FB7185", kind: .spending),
        Category(id: Cat.charity, nameAR: "صدقات وتبرعات", nameEN: "Charity", symbol: "hands.sparkles.fill", colorHex: "#059669", kind: .spending),
        Category(id: Cat.transfers, nameAR: "تحويلات لأشخاص", nameEN: "Transfers out", symbol: "arrow.up.right", colorHex: "#94A3B8", kind: .spending),
        Category(id: Cat.cash, nameAR: "سحب نقدي", nameEN: "Cash", symbol: "banknote.fill", colorHex: "#16A34A", kind: .spending),
        Category(id: Cat.fees, nameAR: "رسوم بنكية", nameEN: "Bank fees", symbol: "percent", colorHex: "#9CA3AF", kind: .spending),
        Category(id: Cat.loans, nameAR: "أقساط وتمويل", nameEN: "Installments", symbol: "creditcard.fill", colorHex: "#7C3AED", kind: .spending),
        Category(id: Cat.other, nameAR: "أخرى", nameEN: "Other", symbol: "square.grid.2x2.fill", colorHex: "#6B7280", kind: .spending),
        Category(id: Cat.salary, nameAR: "راتب ومكافأة", nameEN: "Salary", symbol: "briefcase.fill", colorHex: "#22C55E", kind: .income),
        Category(id: Cat.transferIn, nameAR: "تحويل وارد", nameEN: "Money received", symbol: "arrow.down.left", colorHex: "#10B981", kind: .income),
        Category(id: Cat.refund, nameAR: "استرداد", nameEN: "Refund", symbol: "arrow.uturn.backward", colorHex: "#06B6D4", kind: .income),
        Category(id: Cat.otherIncome, nameAR: "دخل آخر", nameEN: "Other income", symbol: "plus.circle.fill", colorHex: "#84CC16", kind: .income),
        Category(id: Cat.internalMove, nameAR: "بين حساباتي", nameEN: "Between my accounts", symbol: "arrow.left.arrow.right", colorHex: "#64748B", kind: .internalMove),
    ]
}

// MARK: - Banks

struct BankInfo {
    let id: String
    let nameAR: String
    let nameEN: String
    let colorHex: String
    let isWallet: Bool
}

enum Banks {
    static let all: [BankInfo] = [
        BankInfo(id: "rajhi", nameAR: "الراجحي", nameEN: "Al Rajhi", colorHex: "#1D4ED8", isWallet: false),
        BankInfo(id: "snb", nameAR: "الأهلي", nameEN: "SNB", colorHex: "#047857", isWallet: false),
        BankInfo(id: "alinma", nameAR: "الإنماء", nameEN: "Alinma", colorHex: "#92400E", isWallet: false),
        BankInfo(id: "alinmapay", nameAR: "الإنماء باي", nameEN: "alinma pay", colorHex: "#B45309", isWallet: true),
        BankInfo(id: "riyad", nameAR: "بنك الرياض", nameEN: "Riyad Bank", colorHex: "#0E7490", isWallet: false),
        BankInfo(id: "albilad", nameAR: "البلاد", nameEN: "Bank Albilad", colorHex: "#B91C1C", isWallet: false),
        BankInfo(id: "aljazira", nameAR: "الجزيرة", nameEN: "Bank AlJazira", colorHex: "#7E22CE", isWallet: false),
        BankInfo(id: "sab", nameAR: "ساب", nameEN: "SAB", colorHex: "#DC2626", isWallet: false),
        BankInfo(id: "anb", nameAR: "العربي", nameEN: "ANB", colorHex: "#15803D", isWallet: false),
        BankInfo(id: "saib", nameAR: "الاستثمار", nameEN: "SAIB", colorHex: "#1E3A8A", isWallet: false),
        BankInfo(id: "fransi", nameAR: "الفرنسي", nameEN: "BSF", colorHex: "#BE123C", isWallet: false),
        BankInfo(id: "d360", nameAR: "D360", nameEN: "D360", colorHex: "#111827", isWallet: false),
        BankInfo(id: "stcbank", nameAR: "STC Bank", nameEN: "STC Bank", colorHex: "#6D28D9", isWallet: true),
        BankInfo(id: "barq", nameAR: "برق", nameEN: "Barq", colorHex: "#0891B2", isWallet: true),
        BankInfo(id: "urpay", nameAR: "urpay", nameEN: "urpay", colorHex: "#2563EB", isWallet: true),
        BankInfo(id: "tiqmo", nameAR: "تكمو", nameEN: "tiqmo", colorHex: "#9333EA", isWallet: true),
        BankInfo(id: "meem", nameAR: "ميم", nameEN: "meem", colorHex: "#0F766E", isWallet: false),
        BankInfo(id: "enbd", nameAR: "الإمارات دبي", nameEN: "Emirates NBD", colorHex: "#1E40AF", isWallet: false),
        BankInfo(id: "gib", nameAR: "الخليج الدولي", nameEN: "GIB", colorHex: "#334155", isWallet: false),
        BankInfo(id: "vision", nameAR: "فيجن", nameEN: "Vision Bank", colorHex: "#0F172A", isWallet: false),
        BankInfo(id: "cash", nameAR: "كاش", nameEN: "Cash", colorHex: "#16A34A", isWallet: true),
        BankInfo(id: "other", nameAR: "حساب", nameEN: "Account", colorHex: "#475569", isWallet: false),
    ]

    static func info(_ id: String?) -> BankInfo {
        all.first { $0.id == id } ?? all.last!
    }
}
