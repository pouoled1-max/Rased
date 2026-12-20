import Foundation

// Runs on the CI Mac: swiftc Rased/Core/SMSParser.swift Rased/Core/Categorizer.swift tools/ParserTests/main.swift
// Every message below is synthetic (invented amounts, cards and merchants) in the layouts Saudi banks use.

struct Case {
    let name: String
    let sms: String
    var sender: String? = nil
    var kind: TxKind? = nil
    var ignored: IgnoreReason? = nil
    var amount: Double? = nil
    var counterparty: String? = nil      // substring, case-insensitive
    var last4: String? = nil
    var balance: Double? = nil
    var fee: Double? = nil
    var category: String? = nil
    var day: String? = nil               // yyyy-MM-dd HH:mm
    var bank: String? = nil
    var display: String? = nil
}

var riyadh = Calendar(identifier: .gregorian)
riyadh.timeZone = TimeZone(identifier: "Asia/Riyadh")!
let reference = riyadh.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 1, minute: 0))!

let cases: [Case] = [
    Case(name: "Rajhi PoS Apple Pay (dd/mm/yy, tatweel labels)",
         sms: "شراء PoS\nعبر:7712;مدى-ابل باي\nبـSAR 12.5\nلـMacdonald\n\u{061C}18/12/26 13:05",
         kind: .purchase, amount: 12.5, counterparty: "Macdonald", last4: "7712", category: Cat.food, day: "2026-12-18 13:05",
         display: "McDonald's"),
    Case(name: "English POS with balance and glued 'at'",
         sms: "POS Purchase\nMada card: **2290\namount:27.75 SAR\nBalance: 402.10\natBurger Spot\n2026-12-19 20:14",
         kind: .purchase, amount: 27.75, counterparty: "Burger Spot", last4: "2290", balance: 402.10, category: Cat.food,
         day: "2026-12-19 20:14"),
    Case(name: "Barq wallet top-up is internal",
         sms: "Money Added to your Barq wallet\namount: 80.0 SAR\nvia: Apple pay\ncard number: **3344\n2026-12-19 10:02",
         kind: .walletTopUp, amount: 80, category: Cat.internalMove, bank: "barq"),
    Case(name: "Declined purchase is ignored",
         sms: "تم رفض العملية: الرصيد غير كافٍ.\nالعملية: شراء انترنت\nالبطاقة: 1188\nالمبلغ: SAR 44.00\nالحساب: STEAMGAMES\nالتاريخ: 19-12-2026 02:10",
         ignored: .declined),
    Case(name: "Labelled Arabic online purchase",
         sms: "العملية: شراء انترنت\nالبطاقة: 1188\nالمبلغ: SAR 44.00\nالحساب: STEAMGAMES\nالتاريخ: 19-12-2026 02:10",
         kind: .onlinePurchase, amount: 44, counterparty: "STEAMGAMES", last4: "1188", category: Cat.entertainment,
         day: "2026-12-19 02:10"),
    Case(name: "Rajhi internet purchase",
         sms: "شراء إنترنت\nبطاقة: 4411;فيزا\nمن: 9020\nمبلغ: SAR 149.00\nلدى: AMAZON SA\nفي: 26-12-20 22:41",
         kind: .onlinePurchase, amount: 149, counterparty: "AMAZON", last4: "4411", category: Cat.online, display: "Amazon"),
    Case(name: "Rajhi outgoing transfer with fee",
         sms: "حوالة صادرة: محلية\nمن: 9020\nمبلغ: SAR 300\nالى: Fahad\nالى: 5531\nالرسوم: SAR 0.58\nفي: 20/12/26 18:30",
         kind: .transferOut, amount: 300, counterparty: "Fahad", last4: "9020", fee: 0.58, category: Cat.transfers),
    Case(name: "Rajhi incoming transfer",
         sms: "حوالة واردة: محلية\nمبلغ: SAR 1,250.00\nالى: 9020\nمن: Saad\nمن: 7781\nفي: 20/12/26 09:10",
         kind: .transferIn, amount: 1250, counterparty: "Saad", last4: "9020", category: Cat.transferIn),
    Case(name: "Salary",
         sms: "حوالة واردة راتب\nمبلغ: SAR 4,000.00\nالى: 9020\nفي: 27/11/26 06:00",
         kind: .salary, amount: 4000, category: Cat.salary, day: "2026-11-27 06:00"),
    Case(name: "SNB Arabic purchase",
         sms: "شراء\nعبر:*6012 مدى أثير\nبـ:23 SAR\nمن:DR.CAFE COFFEE\nفي:20/12/26 08:12",
         kind: .purchase, amount: 23, counterparty: "DR.CAFE", last4: "6012", category: Cat.coffee, display: "Dr.Cafe"),
    Case(name: "SNB English purchase",
         sms: "Purchase\nVia:*6012 mada Atheer\nAmount:61.25 SAR\nAt:PANDA 0421 RIYADH\nOn:20/12/26 19:40",
         kind: .purchase, amount: 61.25, counterparty: "PANDA", last4: "6012", category: Cat.groceries, display: "Panda"),
    Case(name: "STC Bank online purchase (English)",
         sms: "Online Purchase\nAmount: 39.99 SAR\nCard: Visa *8123\nMerchant: NETFLIX.COM\nDate: 2026-12-15 11:00",
         sender: "STC Bank", kind: .onlinePurchase, amount: 39.99, counterparty: "NETFLIX", last4: "8123",
         category: Cat.subscriptions, bank: "stcbank", display: "Netflix"),
    Case(name: "Alinma one-line POS",
         sms: "شراء SAR 18.40 مدى POS ابل-باي *5521\nمن *Al Rayan Bakery\n21:07 12-19-2026",
         kind: .purchase, amount: 18.4, counterparty: "Al Rayan Bakery", last4: "5521", category: Cat.food),
    Case(name: "Alinma online purchase",
         sms: "شراء إنترنت\nمبلغ SAR 55.00\nبطاقة *5521 مدى-ApplePay\nحساب *7000\nمن متجر الهدايا\nفي 2026-12-18 08:14",
         kind: .onlinePurchase, amount: 55, counterparty: "متجر الهدايا", last4: "5521"),
    Case(name: "Arabic labelled purchase with Indic digits",
         sms: "البنك: مصرف الإنماء\nعملية شراء\nالمبلغ: ٤٥٫٥٠ ريال سعودي\nلدى: مقهى الورد\nالتاريخ والوقت: ٢٠٢٦-١٢-١٩ ٢:٠٥ م\nالرصيد المتاح: ١٬٢٥٤٫٥٠ ر.س\nالبطاقة: **٠٠٤٢",
         kind: .purchase, amount: 45.5, counterparty: "مقهى الورد", last4: "0042", balance: 1254.5, category: Cat.coffee,
         day: "2026-12-19 14:05"),
    Case(name: "One-line Arabic deduction",
         sms: "تم خصم مبلغ 75.00 ريال من حسابك رقم ***3301 لدى ALDREES 4512 بتاريخ 20/12/2026 الرصيد المتاح 980.00 ريال",
         kind: .purchase, amount: 75, counterparty: "ALDREES", last4: "3301", balance: 980, category: Cat.fuel, display: "Aldrees"),
    Case(name: "ATM withdrawal",
         sms: "سحب صراف آلي\nبطاقة: 7712;مدى\nمبلغ: SAR 200\nمكان السحب: ALRAJHI ATM OLAYA\nفي: 20/12/26 16:00",
         kind: .withdrawal, amount: 200, last4: "7712", category: Cat.cash),
    Case(name: "Refund",
         sms: "استرداد مبلغ\nبطاقة: 7712;مدى\nمبلغ: SAR 49.00\nمن: NOON\nفي: 20/12/26 12:00",
         kind: .refund, amount: 49, category: Cat.refund),
    Case(name: "International purchase with SAR total",
         sms: "شراء دولي\nبطاقة: 4411;فيزا\nمبلغ: USD 20.00\nلدى: STEAM PURCHASE\nالدولة: USA\nالمبلغ الإجمالي: SAR 76.12\nفي: 20/12/26 03:00",
         kind: .purchase, amount: 76.12, counterparty: "STEAM", last4: "4411", category: Cat.entertainment),
    Case(name: "Foreign purchase without SAR total",
         sms: "Purchase\nCard: *4411\nAmount: 10.00 USD\nAt: SPOTIFY\nOn: 2026-12-01 10:00",
         kind: .purchase, amount: 37.5, category: Cat.subscriptions),
    Case(name: "Bill payment",
         sms: "سداد فاتورة\nالجهة: شركة الاتصالات السعودية\nمبلغ: SAR 230.00\nمن: 9020\nفي: 20/12/26 10:00",
         kind: .bill, amount: 230, category: Cat.telecom),
    Case(name: "Card payment is internal",
         sms: "سداد بطاقة ائتمانية\nمبلغ: SAR 1,000\nالبطاقة: 4411\nفي: 20/12/26 10:00",
         kind: .cardPayment, amount: 1000, category: Cat.internalMove),
    Case(name: "Purchase at a wallet is internal",
         sms: "شراء PoS\nعبر:7712;مدى-ابل باي\nبـSAR 100\nلـSTC PAY\n20/12/26 11:11",
         kind: .walletTopUp, amount: 100, category: Cat.internalMove),
    Case(name: "Tabby installment",
         sms: "Purchase\nVia:*6012 mada\nAmount:125 SAR\nAt:TABBY\nOn:20/12/26 19:40",
         kind: .purchase, amount: 125, category: Cat.loans, display: "Tabby"),
    Case(name: "OTP ignored",
         sms: "رمز التحقق: 482913 لعملية شراء من AMAZON بمبلغ SAR 149.00. لا تشارك الرمز مع أحد.",
         ignored: .otp),
    Case(name: "English OTP ignored",
         sms: "Your OTP for purchase of SAR 30.00 at NOON is 551234. Do not share it.",
         ignored: .otp),
    Case(name: "Due reminder ignored",
         sms: "تذكير: المبلغ المستحق على بطاقتك الائتمانية SAR 820.00 وتاريخ الاستحقاق 2026-12-28",
         ignored: .dueReminder),
    Case(name: "Promo ignored",
         sms: "عرض خاص! احصل على استرداد نقدي حتى 50 ريال عند الدفع ببطاقتك. سارع",
         ignored: .promo),
    Case(name: "English one-line purchase",
         sms: "Purchase of SAR 18.00 at JAHEZ using card ending 2290 on 20/12/2026 21:00. Available balance SAR 384.10",
         kind: .purchase, amount: 18, counterparty: "JAHEZ", last4: "2290", balance: 384.1, category: Cat.delivery),
    Case(name: "Generic incoming transfer by label",
         sms: "Local Transfer\nAmount: SAR 500\nFrom: Khalid Ali\nTo: **9020\nDate: 2026-12-20 13:00",
         kind: .transferIn, amount: 500, counterparty: "Khalid"),
]

var failures = 0
for c in cases {
    var problems: [String] = []
    let outcome = SMSParser.parse(c.sms, sender: c.sender, reference: reference, calendar: riyadh)
    switch outcome {
    case .ignored(let reason):
        if let want = c.ignored {
            if want != reason { problems.append("ignored as \(reason), expected \(want)") }
        } else {
            problems.append("ignored (\(reason)) but should be a transaction")
        }
    case .unrecognized:
        problems.append("unrecognized")
    case .transaction(let p):
        if c.ignored != nil { problems.append("parsed as \(p.kind) but should be ignored") }
        if let k = c.kind, k != p.kind { problems.append("kind \(p.kind) != \(k)") }
        if let a = c.amount, abs(a - p.amount) > 0.01 { problems.append("amount \(p.amount) != \(a)") }
        if let cp = c.counterparty, !(p.counterparty ?? "").lowercased().contains(cp.lowercased()) {
            problems.append("counterparty '\(p.counterparty ?? "nil")' !~ '\(cp)'")
        }
        if let l = c.last4, l != p.last4 { problems.append("last4 \(p.last4 ?? "nil") != \(l)") }
        if let b = c.balance, abs(b - (p.balance ?? -1)) > 0.01 { problems.append("balance \(String(describing: p.balance)) != \(b)") }
        if let f = c.fee, abs(f - (p.fee ?? -1)) > 0.01 { problems.append("fee \(String(describing: p.fee)) != \(f)") }
        if let bank = c.bank, bank != p.bank { problems.append("bank \(p.bank ?? "nil") != \(bank)") }
        if let cat = c.category {
            let got = Categorizer.category(kind: p.kind, counterparty: p.counterparty, text: c.sms)
            if got != cat { problems.append("category \(got) != \(cat)") }
        }
        if let d = c.display {
            let got = Categorizer.displayName(p.counterparty)
            if got != d { problems.append("display '\(got)' != '\(d)'") }
        }
        if let want = c.day {
            let f = DateFormatter()
            f.calendar = riyadh
            f.timeZone = riyadh.timeZone
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy-MM-dd HH:mm"
            let got = p.date.map { f.string(from: $0) } ?? "nil"
            if got != want { problems.append("date \(got) != \(want)") }
        }
    }
    if problems.isEmpty {
        print("✅ \(c.name)")
    } else {
        failures += 1
        print("❌ \(c.name): " + problems.joined(separator: "; "))
    }
}

// Display-name clean-up
let names: [(String, String)] = [
    ("AL NAKHEEL BAKERY 0123 RIYADH SA", "Al Nakheel Bakery"),
    ("HUNGERSTATION*ORDER 55", "HungerStation"),
    ("مطعم الريف فرع 3", "مطعم الريف"),
]
for (raw, want) in names {
    let got = Categorizer.displayName(raw)
    if got == want { print("✅ display \(raw)") } else { failures += 1; print("❌ display '\(raw)' → '\(got)' (want '\(want)')") }
}

print(failures == 0 ? "\nAll \(cases.count + names.count) parser checks passed." : "\n\(failures) parser check(s) failed.")
exit(failures == 0 ? 0 : 1)
