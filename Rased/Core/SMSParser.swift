import Foundation

// Reads Saudi bank / wallet SMS (Arabic and English) and turns them into a transaction.
// Pure Foundation so it can be unit-tested on its own (see tools/ParserTests).

// MARK: - Public types

enum TxKind: String, Codable, CaseIterable {
    case purchase, onlinePurchase, withdrawal, transferOut, transferIn, salary, refund
    case bill, fee, deposit, loanPayment, cardPayment, walletTopUp, ownTransfer, otherIn, otherOut

    var flow: Flow {
        switch self {
        case .purchase, .onlinePurchase, .withdrawal, .transferOut, .bill, .fee, .loanPayment, .otherOut:
            return .expense
        case .transferIn, .salary, .deposit, .otherIn:
            return .income
        case .refund:
            return .refund
        case .cardPayment, .walletTopUp, .ownTransfer:
            return .internalTransfer
        }
    }
}

enum Flow: String, Codable, CaseIterable {
    case expense, income, refund, internalTransfer
}

enum IgnoreReason: String, Codable {
    case otp, declined, notTransaction, dueReminder, promo, noAmount
}

struct ParsedSMS: Equatable {
    var kind: TxKind
    var amount: Double
    var currency: String = "SAR"
    var originalAmount: Double? = nil
    var originalCurrency: String? = nil
    var fee: Double? = nil
    var balance: Double? = nil
    var counterparty: String? = nil
    var cardLast4: String? = nil
    var accountLast4: String? = nil
    var bank: String? = nil
    var cardType: String? = nil
    var applePay: Bool = false
    var date: Date? = nil

    var flow: Flow { kind.flow }
    var last4: String? { cardLast4 ?? accountLast4 }
}

enum ParseOutcome {
    case transaction(ParsedSMS)
    case ignored(IgnoreReason)
    case unrecognized
}

// MARK: - Regex helpers

final class RX {
    private static var cache: [String: NSRegularExpression] = [:]
    private static let lock = NSLock()

    static func get(_ pattern: String, _ options: NSRegularExpression.Options = [.caseInsensitive]) -> NSRegularExpression? {
        let key = "\(options.rawValue)|\(pattern)"
        lock.lock()
        defer { lock.unlock() }
        if let cached = cache[key] { return cached }
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else {
            assertionFailure("Bad regex: \(pattern)")
            return nil
        }
        cache[key] = regex
        return regex
    }
}

extension String {
    var nsLength: Int { (self as NSString).length }

    func rxMatches(_ pattern: String, _ options: NSRegularExpression.Options = [.caseInsensitive]) -> Bool {
        guard let regex = RX.get(pattern, options) else { return false }
        return regex.firstMatch(in: self, range: NSRange(location: 0, length: nsLength)) != nil
    }

    /// Capture groups of the first match (index 0 = whole match). Missing groups are "".
    func rxGroups(_ pattern: String, _ options: NSRegularExpression.Options = [.caseInsensitive]) -> [String]? {
        guard let regex = RX.get(pattern, options),
              let match = regex.firstMatch(in: self, range: NSRange(location: 0, length: nsLength)) else { return nil }
        let ns = self as NSString
        var out: [String] = []
        for i in 0..<match.numberOfRanges {
            let r = match.range(at: i)
            out.append(r.location == NSNotFound ? "" : ns.substring(with: r))
        }
        return out
    }

    func rxAll(_ pattern: String, _ options: NSRegularExpression.Options = [.caseInsensitive]) -> [NSTextCheckingResult] {
        guard let regex = RX.get(pattern, options) else { return [] }
        return regex.matches(in: self, range: NSRange(location: 0, length: nsLength))
    }

    func rxReplace(_ pattern: String, with template: String, _ options: NSRegularExpression.Options = [.caseInsensitive]) -> String {
        guard let regex = RX.get(pattern, options) else { return self }
        return regex.stringByReplacingMatches(in: self, range: NSRange(location: 0, length: nsLength), withTemplate: template)
    }

    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

// MARK: - Parser

enum SMSParser {

    // MARK: Normalisation

    /// Removes direction marks, converts Arabic-Indic digits and separators, unifies line breaks.
    static func normalize(_ raw: String) -> String {
        var out = String.UnicodeScalarView()
        for scalar in raw.unicodeScalars {
            let v = scalar.value
            switch v {
            case 0x200B...0x200F, 0x202A...0x202E, 0x2066...0x2069, 0x061C, 0xFEFF, 0x0D:
                continue
            case 0x0660...0x0669:
                if let s = Unicode.Scalar(v - 0x0660 + 0x30) { out.append(s) }
            case 0x06F0...0x06F9:
                if let s = Unicode.Scalar(v - 0x06F0 + 0x30) { out.append(s) }
            case 0x066B:
                out.append(".")
            case 0x066C:
                out.append(",")
            case 0x00A0, 0x2007, 0x202F, 0x2009:
                out.append(" ")
            case 0x2028, 0x2029:
                out.append("\n")
            default:
                out.append(scalar)
            }
        }
        var s = String(out)
        s = s.replacingOccurrences(of: " | ", with: "\n")
        s = s.replacingOccurrences(of: "\\n", with: "\n")
        return s
    }

    /// Lower-cases and folds Arabic letter variants so keyword checks are forgiving.
    static func fold(_ s: String) -> String {
        var r = s.lowercased()
        let pairs: [(String, String)] = [("أ", "ا"), ("إ", "ا"), ("آ", "ا"), ("ٱ", "ا"), ("ى", "ي"), ("ة", "ه"),
                                         ("ـ", ""), ("ؤ", "و"), ("ئ", "ي"), ("ک", "ك"), ("ی", "ي")]
        for (a, b) in pairs { r = r.replacingOccurrences(of: a, with: b) }
        let scalars = r.unicodeScalars.filter { !(0x064B...0x0652).contains($0.value) && $0.value != 0x0670 }
        return String(String.UnicodeScalarView(scalars))
    }

    // MARK: Entry point

    static func parse(_ raw: String, sender: String? = nil, reference: Date = Date(),
                      calendar: Calendar = .current) -> ParseOutcome {
        let text = normalize(raw).trimmed
        guard !text.isEmpty else { return .ignored(.notTransaction) }
        let folded = fold(text)
        let lines = text.components(separatedBy: "\n").map { $0.trimmed }.filter { !$0.isEmpty }
        let fields = lines.compactMap(parseField)

        // Head: first line plus an explicit "type" field, if any.
        var head = fold(lines.first ?? "")
        for f in fields where ["العمليه", "نوع العمليه", "type", "transaction type", "transaction", "العمليه المنفذه"].contains(f.label) {
            head += " " + fold(f.value)
        }

        // 1. Messages that are never transactions.
        if isOTP(folded) { return .ignored(.otp) }
        if isDeclined(folded) { return .ignored(.declined) }
        if folded.rxMatches(promoStrongPattern) { return .ignored(.promo) }
        let strongVerb = head.rxMatches(strongVerbPattern) || (lines.count <= 2 && folded.rxMatches(strongVerbPattern))
        if !strongVerb {
            if folded.rxMatches(dueReminderPattern) { return .ignored(.dueReminder) }
            if folded.rxMatches(promoPattern) { return .ignored(.promo) }
            if folded.rxMatches(infoPattern) { return .ignored(.notTransaction) }
        }

        // 2. Money mentions.
        let mentions = moneyMentions(text)
        guard let pick = pickAmount(mentions) else {
            return looksFinancial(folded) ? .unrecognized : .ignored(.noAmount)
        }

        // 3. Kind.
        guard var kind = detectKind(head: head, folded: folded) else {
            return .unrecognized
        }
        if kind == .purchase, (head + " " + folded).rxMatches(#"انترنت|online|internet|e-?commerce|الكتروني|ecom|عبر الانترنت"#) {
            kind = .onlinePurchase
        }

        var result = ParsedSMS(kind: kind, amount: pick.sar)
        if let orig = pick.original {
            result.originalAmount = orig.value
            result.originalCurrency = orig.currency
        }
        result.fee = mentions.first(where: { $0.cls == .fee })?.value
        result.balance = mentions.first(where: { $0.cls == .balance })?.value

        // 4. Card / account.
        let ids = extractIDs(fields: fields, text: text, kind: kind)
        result.cardLast4 = ids.card
        result.accountLast4 = ids.account

        // 5. Counterparty (merchant or person).
        result.counterparty = extractCounterparty(fields: fields, text: text, kind: kind)

        // 6. Bank, card type, Apple Pay.
        result.bank = detectBank(sender: sender, head: head, folded: folded)
        result.applePay = folded.rxMatches(#"ابل[ -]?باي|apple ?pay|ابل-باي"#)
        if folded.rxMatches(#"مدي|mada"#) { result.cardType = "mada" }
        else if folded.rxMatches(#"visa|فيزا"#) { result.cardType = "visa" }
        else if folded.rxMatches(#"master|ماستر"#) { result.cardType = "mastercard" }
        if folded.rxMatches(#"ائتمان|ايتمان|credit card|الائتمانيه"#) { result.cardType = "credit" }

        // 7. Internal moves: paying a wallet (Barq, STC Bank, urpay...) from a card is not spending.
        if (kind == .purchase || kind == .onlinePurchase || kind == .transferOut),
           let cp = result.counterparty, fold(cp).rxMatches(walletPattern) {
            result.kind = .walletTopUp
        }
        if kind == .walletTopUp, head.rxMatches(#"added to your|to your .{0,20}wallet|الي محفظتك|في محفظتك"#) {
            // The SMS comes from the wallet itself: the card listed is the funding card.
            if let card = result.cardLast4 { result.counterparty = "•• " + card }
            result.cardLast4 = nil
            result.accountLast4 = nil
        }

        // 8. Date.
        result.date = parseDate(text, reference: reference, calendar: calendar)
        return .transaction(result)
    }

    // MARK: Keyword sets (folded)

    static let otpPattern = #"\botp\b|one[ -]?time|verification|passcode|activation code|security code|رمز التحقق|رمز التفعيل|رمز الدخول|رمز التاكيد|رمز المرور|رمز الامان|كلمه المرور|كلمه السر|الرقم السري|لا تشارك|لاتشارك|do not share|don'?t share|رمز[^\n]{0,25}\d{4,8}|code[^\n]{0,12}\d{4,8}"#
    static let declinedPattern = #"رفض|مرفوض|declined|rejected|insufficient|غير كاف|لم تتم|لم يتم|فشل|failed|unsuccessful|not completed|could not be completed|was not processed"#
    static let strongVerbPattern = #"شراء|purchase|\bpos\b|سحب|withdraw|حواله|تحويل|transfer|تم خصم|خصم مبلغ|debited|credited|اضيف|تم ايداع|ايداع|deposit|استرداد|refund|سداد|\bpaid\b|payment|راتب|salary|added|قسط"#
    static let dueReminderPattern = #"المبلغ المستحق|القيمه المستحقه|الحد الادني|minimum due|min\.? due|total due|amount due|due date|تاريخ الاستحقاق|تذكير|reminder|كشف حساب|statement"#
    static let promoStrongPattern = #"احصل علي|عرض خاص|سارع|بادر ب|لفتره محدوده|limited time|get up to|apply now|قدم الان|\boffer\b|\bpromo"#
    static let promoPattern = #"عرض|عروض|\boffer|promo|احصل|get up to|cashback|كاش باك|سارع|بادر|apply now|قدم الان|تمويل شخصي|لفتره محدوده|limited time"#
    static let infoPattern = #"تسجيل دخول|تم الدخول|login|log in|اضافه مستفيد|beneficiary (?:has been )?added|تم تفعيل|activated|تحديث بيانات|update your|تم اصدار|issued|تغيير|changed"#
    static let walletPattern = #"barq|(?<![\p{L}])برق(?![\p{L}])|stc ?pay|stc ?bank|اس تي سي باي|urpay|يور ?باي|tiqmo|تكمو|alinma ?pay|الانماء باي|\bd360\b|wallet top|محفظه|mobily ?pay|friendi ?pay|hala ?wallet|\bmeem\b"#

    static func isOTP(_ folded: String) -> Bool { folded.rxMatches(otpPattern) }
    static func isDeclined(_ folded: String) -> Bool { folded.rxMatches(declinedPattern) }

    static func looksFinancial(_ folded: String) -> Bool {
        folded.rxMatches(#"sar|ريال|ر\.س|مبلغ|amount|رصيد|balance|شراء|purchase|حواله|transfer"#)
    }

    // Ordered: first match wins.
    static let kindRules: [(String, TxKind)] = [
        (#"راتب|salary|payroll|مسير الرواتب"#, .salary),
        (#"money added|added to your|adding money|add money|شحن|تعبئه|top ?-?up|recharge|اضافه رصيد|ايداع في المحفظه|wallet funded"#, .walletTopUp),
        (#"بين حساباتك|بين حساباتي|between your accounts|own accounts?|تحويل بين الحسابات|حواله بين حسابات"#, .ownTransfer),
        (#"سداد بطاقه|تسديد بطاقه|سداد البطاقه|تسديد البطاقه|سداد مستحقات البطاقه|credit card payment|card payment|payment to (?:your )?(?:credit )?card|cc payment|تسديد مستحقات"#, .cardPayment),
        (#"استرداد|استرجاع|refund|reversal|reversed|reverse|عكس|عكسيه|الغاء حجز|amount release|released|مرتجع|chargeback"#, .refund),
        (#"قسط|اقساط|installment|instalment|\bloan|تمويل"#, .loanPayment),
        (#"سحب|withdrawal|withdraw|\batm\b|صراف"#, .withdrawal),
        (#"سداد فاتوره|سداد|فاتوره|فواتير|bill payment|bill pay|\bsadad\b|مدفوعات حكوميه|مدفوعات|government payment|\bmoi\b"#, .bill),
        (#"رسوم|\bfees?\b|annual fee|\bcharges\b"#, .fee),
        (#"صادره|صادر|outgoing|outward|transfer to|sent to|debit transfer|تحويل الي|حواله الي|you sent|send money|money sent"#, .transferOut),
        (#"وارده|وارد|incoming|inward|received|credit transfer|you received|money received|استلام|تحويل من|حواله من"#, .transferIn),
        (#"ايداع|deposit|credited|اضيف|تم اضافه|اضافه مبلغ"#, .deposit),
        (#"حواله|تحويل|transfer"#, .transferOut),
        (#"شراء|purchase|\bpos\b|\bpaid\b|payment|دفع|مشتريات|\bspent\b|apple ?pay|ابل باي|\bmada\b|debited|تم خصم|خصم مبلغ|\bمدين\b"#, .purchase),
    ]

    static func detectKind(head: String, folded: String) -> TxKind? {
        func run(_ s: String) -> TxKind? {
            for (pattern, kind) in kindRules where s.rxMatches(pattern) { return kind }
            return nil
        }
        guard var kind = run(head) ?? run(folded) else { return nil }
        // Generic "transfer": decide the direction from the rest of the message.
        if kind == .transferOut, !head.rxMatches(#"صادر|outgoing|outward|transfer to|sent|الي"#) {
            let inbound = folded.rxMatches(#"(?:^|\n)\s*(?:من|from|المرسل|sender)\b\s*[:：]?\s*[^\s\d*•:：]|credited|اضيف|وارد|received"#)
            let outbound = folded.rxMatches(#"(?:^|\n)\s*(?:الي|to|المستفيد|beneficiary)\b\s*[:：]?\s*[^\s\d*•:：]|debited|تم خصم|المستفيد"#)
            if inbound && !outbound { kind = .transferIn }
        }
        return kind
    }

    // MARK: Fields

    struct Field {
        let label: String   // folded
        let value: String   // original
    }

    static func parseField(_ line: String) -> Field? {
        // "label: value" (label has letters and no digits)
        if let g = line.rxGroups(#"^\s*([^:：\n0-9]{1,32}?)\s*[:：]\s*(.*?)\s*$"#) {
            let label = fold(g[1]).trimmed
            if label.rxMatches(#"\p{L}"#) { return Field(label: label, value: g[2].trimmed) }
        }
        // Arabic prefixes written with a tatweel: "بـSAR 7", "لـMacdonald"
        if let g = line.rxGroups(#"^\s*(بـ|لـ)\s*(.+)$"#) {
            return Field(label: fold(g[1]), value: g[2].trimmed)
        }
        // "لMacdonald" (no tatweel, Latin follows)
        if let g = line.rxGroups(#"^\s*(ب|ل)(?=[A-Za-z0-9*])(.+)$"#) {
            return Field(label: g[1], value: g[2].trimmed)
        }
        // "atAl", "at STARBUCKS" (not "Atheer", not "ATM")
        if let g = line.rxGroups(#"^\s*[Aa]t(?:\s*[:：]\s*|\s+|(?=[A-Z*]))(.+)$"#, []) {
            return Field(label: "at", value: g[1].trimmed)
        }
        // English prefixes without colon
        if let g = line.rxGroups(#"^\s*(to|from|via|on|merchant)\b\s+(.+)$"#) {
            return Field(label: g[1].lowercased(), value: g[2].trimmed)
        }
        // Arabic prefixes without colon: "من متجر", "لدى STARBUCKS", "في 2025-..."
        if let g = line.rxGroups(#"^\s*(لدى|لدي|عند|من|الى|إلى|الي|عبر|في|بواسطه|بواسطة|بطاقة|بطاقه|البطاقة|البطاقه|حساب|الحساب)\s+(.+)$"#) {
            return Field(label: fold(g[1]), value: g[2].trimmed)
        }
        return nil
    }

    // MARK: Money

    enum MentionClass { case amount, total, balance, fee, ignore }

    struct Mention {
        var value: Double
        var currency: String?
        var location: Int
        var length: Int
        var cls: MentionClass = .amount
    }

    static let currencyAlternatives = #"SAR|S\.R\.?|SR|ر\.س\.?|رس|ريال(?:\s*سعودي)?|﷼|\x{20C1}|USD|US\$|\$|EUR|€|GBP|£|AED|درهم(?:\s*اماراتي)?|KWD|BHD|QAR|OMR|EGP|JOD|TRY|INR|PKR|JPY|CNY|CAD|AUD|CHF|MYR|IDR|THB|MAD"#
    static let numberPattern = #"[0-9][0-9,]*(?:\.[0-9]+)?"#

    static let fx: [String: Double] = [
        "SAR": 1, "USD": 3.75, "EUR": 4.05, "GBP": 4.75, "AED": 1.021, "KWD": 12.2, "BHD": 9.95,
        "QAR": 1.03, "OMR": 9.74, "EGP": 0.077, "JOD": 5.29, "TRY": 0.11, "INR": 0.044, "PKR": 0.0134,
        "JPY": 0.025, "CNY": 0.52, "CAD": 2.7, "AUD": 2.45, "CHF": 4.3, "MYR": 0.85, "IDR": 0.00023,
        "THB": 0.11, "MAD": 0.39,
    ]

    static func currencyCode(_ token: String) -> String {
        let t = token.trimmed
        let u = t.uppercased()
        if u == "SAR" || u.hasPrefix("S.R") || u == "SR" || t.hasPrefix("ر.س") || t == "رس" || t.hasPrefix("ريال") || t == "﷼" || t == "\u{20C1}" {
            return "SAR"
        }
        if u == "$" || u == "US$" || u == "USD" { return "USD" }
        if t == "€" { return "EUR" }
        if t == "£" { return "GBP" }
        if t.hasPrefix("درهم") { return "AED" }
        return u
    }

    static func number(_ s: String) -> Double? {
        Double(s.replacingOccurrences(of: ",", with: ""))
    }

    static func moneyMentions(_ text: String) -> [Mention] {
        let ns = text as NSString
        var found: [Mention] = []
        let cur = currencyAlternatives
        let num = numberPattern
        // currency before number: "SAR 25.00", "بـSAR 7"
        for m in text.rxAll(#"(?<![A-Za-z\u0621-\u063F\u0641-\u064A])("# + cur + #")[ \t]*("# + num + #")"#) {
            let c = ns.substring(with: m.range(at: 1))
            if let v = number(ns.substring(with: m.range(at: 2))) {
                found.append(Mention(value: v, currency: currencyCode(c), location: m.range.location, length: m.range.length))
            }
        }
        // number before currency: "15.00 SAR", "٤٥٫٥٠ ريال"
        for m in text.rxAll("(" + num + #")[ \t]*("# + cur + #")(?![\p{L}])"#) {
            let c = ns.substring(with: m.range(at: 2))
            if let v = number(ns.substring(with: m.range(at: 1))) {
                found.append(Mention(value: v, currency: currencyCode(c), location: m.range.location, length: m.range.length))
            }
        }
        // labelled number without currency: "Balance: 13.51", "المبلغ: 50"
        let labels = #"مبلغ|المبلغ|بمبلغ|قيمة|القيمة|بقيمة|قيمه|رصيد|الرصيد|رصيدك|المتاح|المتوفر|رسوم|الرسوم|الإجمالي|الاجمالي|إجمالي|اجمالي|amount|amt|balance|bal|available|avl|fees?|total"#
        for m in text.rxAll(#"(?<![\p{L}])(?:"# + labels + #")[ \t]*[:：]?[ \t]*("# + num + #")(?![0-9/\-:])"#) {
            let r = m.range(at: 1)
            if let v = number(ns.substring(with: r)) {
                found.append(Mention(value: v, currency: nil, location: r.location, length: r.length))
            }
        }

        // De-duplicate overlapping matches; keep the one that carries a currency.
        found.sort { a, b in
            if a.location != b.location { return a.location < b.location }
            return (a.currency != nil) && (b.currency == nil)
        }
        var merged: [Mention] = []
        for m in found {
            if let last = merged.last, m.location < last.location + last.length {
                if last.currency == nil && m.currency != nil { merged[merged.count - 1] = m }
                continue
            }
            merged.append(m)
        }

        // Classify each mention by the words just before it.
        var prevEnd = 0
        for i in merged.indices {
            let loc = merged[i].location
            let lineStartRange = ns.range(of: "\n", options: .backwards, range: NSRange(location: 0, length: loc))
            let lineStart = lineStartRange.location == NSNotFound ? 0 : lineStartRange.location + 1
            let start = max(lineStart, prevEnd)
            var context = loc > start ? ns.substring(with: NSRange(location: start, length: loc - start)) : ""
            if context.trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters)).isEmpty, lineStart > 0 {
                // Value alone on its line: use the previous line as the label.
                let prevLineEnd = lineStart - 1
                let prevStartRange = ns.range(of: "\n", options: .backwards, range: NSRange(location: 0, length: prevLineEnd))
                let prevStart = prevStartRange.location == NSNotFound ? 0 : prevStartRange.location + 1
                if prevLineEnd > prevStart, prevStart >= prevEnd {
                    context = ns.substring(with: NSRange(location: prevStart, length: prevLineEnd - prevStart))
                }
            }
            merged[i].cls = classify(context: context)
            prevEnd = loc + merged[i].length
        }
        return merged.filter { $0.value > 0 }
    }

    static func classify(context: String) -> MentionClass {
        let f = fold(context)
        if f.rxMatches(#"سعر الصرف|exchange|\brate\b"#) { return .ignore }
        if f.rxMatches(#"المتبقي|remaining|\blimit\b|الحد|حد الصرف|حد الائتمان|المستحق|\bdue\b|الحد الادني"#) { return .ignore }
        if f.rxMatches(#"رصيد|balance|\bbal\b|المتاح|المتوفر|available|\bavl\b"#) { return .balance }
        if f.rxMatches(#"رسوم|\bfees?\b|\bcharges?\b|عموله|\bvat\b|ضريبه"#) { return .fee }
        if f.rxMatches(#"اجمالي|\btotal\b|بالريال|المعادل|equivalent|in sar"#) { return .total }
        return .amount
    }

    struct AmountPick {
        var sar: Double
        var original: (value: Double, currency: String)?
    }

    static func pickAmount(_ mentions: [Mention]) -> AmountPick? {
        let totalsSAR = mentions.filter { $0.cls == .total && ($0.currency == nil || $0.currency == "SAR") }
        let amounts = mentions.filter { $0.cls == .amount }
        guard let first = amounts.first ?? mentions.first(where: { $0.cls == .total }) else { return nil }
        let currency = first.currency ?? "SAR"
        if currency == "SAR" {
            guard first.value < 10_000_000 else { return nil }
            return AmountPick(sar: first.value, original: nil)
        }
        // Foreign currency: prefer the SAR total printed by the bank, else an approximate rate.
        if let total = totalsSAR.first {
            return AmountPick(sar: total.value, original: (first.value, currency))
        }
        if let sarAmount = amounts.dropFirst().first(where: { $0.currency == "SAR" }) {
            return AmountPick(sar: sarAmount.value, original: (first.value, currency))
        }
        let rate = fx[currency] ?? 1
        return AmountPick(sar: (first.value * rate * 100).rounded() / 100, original: (first.value, currency))
    }

    // MARK: Card and account

    static func extractIDs(fields: [Field], text: String, kind: TxKind) -> (card: String?, account: String?) {
        func last4(_ value: String) -> String? {
            value.rxGroups(#"(?<![0-9])([0-9]{4})(?![0-9])"#)?[1]
        }
        func digitsOnly(_ value: String) -> Bool {
            !value.isEmpty && value.rxMatches(#"^[\s*#•xX.;:0-9-]+$"#) && value.rxMatches(#"[0-9]{4}"#)
        }
        var card: String?
        var account: String?
        for f in fields {
            let l = f.label
            if card == nil, l.contains("بطاق") || l.contains("card") || l == "عبر" || l == "via" || l == "mada" || l == "مدي" {
                if let d = last4(f.value), !f.value.rxMatches(#"[0-9]{1,2}[-/][0-9]{1,2}[-/][0-9]{2,4}"#) { card = d }
            }
            if account == nil, l.contains("حساب") || l.contains("account") || l == "acc" || l == "iban" {
                if digitsOnly(f.value) { account = last4(f.value) }
            }
        }
        if account == nil {
            // Own account in "from" (outgoing / purchases) or "to" (incoming), when it is just digits.
            let ownLabels: [String] = (kind == .transferIn || kind == .salary || kind == .deposit) ? ["الي", "to", "لحساب"] : ["من", "from"]
            for f in fields where ownLabels.contains(f.label) && digitsOnly(f.value) {
                account = last4(f.value)
                break
            }
        }
        if card == nil {
            if let g = text.rxGroups(#"(?:ending|ends with|ending in|ending with|تنتهي ب|المنتهيه ب|المنتهية ب)\s*[:\-]?\s*\**\s*([0-9]{4})"#) {
                card = g[1]
            } else if account == nil, let g = text.rxGroups(#"\*{1,}\s*([0-9]{4})(?![0-9])"#) {
                card = g[1]
            }
        }
        return (card, account)
    }

    // MARK: Counterparty

    static let purchaseLabels = ["لدي", "ل", "at", "merchant", "merchant name", "التاجر", "اسم التاجر", "المتجر", "store", "shop",
                                 "عند", "من", "from", "الحساب", "الجهه", "location", "الموقع", "في"]
    static let transferOutLabels = ["الي", "to", "المستفيد", "اسم المستفيد", "beneficiary", "beneficiary name", "ل", "لحساب",
                                    "recipient", "المستلم"]
    static let transferInLabels = ["من", "from", "المرسل", "اسم المرسل", "مرسل من", "sender", "sender name", "المحول", "by"]
    static let withdrawalLabels = ["مكان السحب", "الموقع", "location", "atm", "at", "لدي", "من", "عند", "في"]
    static let billLabels = ["الجهه", "المفوتر", "biller", "الخدمه", "service", "لدي", "ل", "to", "at", "merchant", "الي"]

    static func extractCounterparty(fields: [Field], text: String, kind: TxKind) -> String? {
        let labels: [String]
        switch kind {
        case .transferOut, .ownTransfer: labels = transferOutLabels
        case .transferIn, .salary, .deposit, .otherIn: labels = transferInLabels
        case .withdrawal: labels = withdrawalLabels
        case .bill, .loanPayment, .fee: labels = billLabels + purchaseLabels
        default: labels = purchaseLabels
        }
        for label in labels {
            for f in fields where f.label == label {
                if let v = cleanCounterparty(f.value) { return v }
            }
        }
        // One-line messages: "... لدى STARBUCKS بمبلغ ...", "... at NOON on ..."
        if let g = text.rxGroups(#"(?<![\p{L}])(?:لدى|لدي|عند|من متجر|at|merchant)\s*[:：]?\s*([^\n،,]+?)(?=\s+(?:بمبلغ|بقيمة|بتاريخ|في\s|on\s|for\s|using|via|amount|بواسطة|من خلال)|[\n،,]|\.\s|\s*$)"#) {
            if let v = cleanCounterparty(g[1]) { return v }
        }
        return nil
    }

    static func cleanCounterparty(_ raw: String) -> String? {
        var v = raw.trimmed
        v = v.rxReplace(#"^[*#•\s]+"#, with: "")
        v = v.rxReplace(#"\s{2,}"#, with: " ")
        v = v.trimmingCharacters(in: CharacterSet(charactersIn: " .،,;:-"))
        guard v.rxMatches(#"\p{L}"#) else { return nil }
        let f = fold(v)
        // Not a merchant: amounts, dates, own account words, card types.
        if f.rxMatches(#"^(sar|ريال|ر\.س|usd)\s*[0-9]"#) { return nil }
        if f.rxMatches(#"^[0-9]{1,4}[-/][0-9]{1,2}[-/][0-9]{1,4}"#) { return nil }
        if f.rxMatches(#"^(حساب|حسابك|بطاق|account|your|card|البطاقه|رقم|mada|مدي|visa|apple ?pay|ابل باي)"#) && !f.rxMatches(walletPattern) { return nil }
        if v.count > 48 { v = String(v.prefix(48)).trimmed }
        return v
    }

    // MARK: Bank

    static let bankRules: [(String, String)] = [
        (#"rajhi|الراجحي"#, "rajhi"),
        (#"\bsnb\b|alahli|al ahli|الاهلي|\bncb\b"#, "snb"),
        (#"alinma ?pay|الانماء باي"#, "alinmapay"),
        (#"alinma|الانماء"#, "alinma"),
        (#"riyad ?bank|بنك الرياض|riyadbank"#, "riyad"),
        (#"albilad|al bilad|بنك البلاد"#, "albilad"),
        (#"jazira|الجزيره"#, "aljazira"),
        (#"saudi awwal|\bsab\b|(?<![\p{L}])ساب(?![\p{L}])|البنك الاول"#, "sab"),
        (#"\banb\b|العربي الوطني|arab national"#, "anb"),
        (#"\bsaib\b|بنك الاستثمار|السعودي للاستثمار"#, "saib"),
        (#"fransi|الفرنسي"#, "fransi"),
        (#"\bd ?360\b"#, "d360"),
        (#"stc ?bank|stc ?pay|stcpay|اس تي سي"#, "stcbank"),
        (#"\bbarq\b|(?<![\p{L}])برق(?![\p{L}])"#, "barq"),
        (#"urpay|يور ?باي"#, "urpay"),
        (#"tiqmo|تكمو"#, "tiqmo"),
        (#"\bmeem\b|(?<![\p{L}])ميم(?![\p{L}])"#, "meem"),
        (#"emirates ?nbd|الامارات دبي"#, "enbd"),
        (#"\bgib\b|الخليج الدولي"#, "gib"),
        (#"vision ?bank|فيجن"#, "vision"),
    ]

    static func detectBank(sender: String?, head: String, folded: String) -> String? {
        if let s = sender, !s.trimmed.isEmpty {
            let fs = fold(s)
            for (p, id) in bankRules where fs.rxMatches(p) { return id }
        }
        for (p, id) in bankRules where head.rxMatches(p) { return id }
        // Wallet SMS name themselves in the body ("your Barq wallet", "stc bank").
        if let g = folded.rxGroups(#"(?:your|محفظتك في|حسابك في|in your)\s+([a-z\u0621-\u064a ]{3,20}?)\s+(?:wallet|account|محفظه)"#) {
            for (p, id) in bankRules where g[1].rxMatches(p) { return id }
        }
        if folded.rxMatches(#"مصرف الراجحي|alrajhi bank"#) { return "rajhi" }
        return nil
    }

    // MARK: Date

    static func parseDate(_ text: String, reference: Date, calendar: Calendar) -> Date? {
        var cal = calendar
        cal.locale = Locale(identifier: "en_US_POSIX")
        var candidates: [DateComponents] = []

        func add(y: Int, m: Int, d: Int) {
            guard (1...12).contains(m), (1...31).contains(d), (2000...2100).contains(y) else { return }
            candidates.append(DateComponents(year: y, month: m, day: d))
        }

        if let g = text.rxGroups(#"(?<![0-9])([0-9]{4})[-/.]([0-9]{1,2})[-/.]([0-9]{1,2})(?![0-9])"#) {
            let y = Int(g[1]) ?? 0, a = Int(g[2]) ?? 0, b = Int(g[3]) ?? 0
            add(y: y, m: a, d: b)
            add(y: y, m: b, d: a)
        } else if let g = text.rxGroups(#"(?<![0-9])([0-9]{1,2})[-/.]([0-9]{1,2})[-/.]([0-9]{4})(?![0-9])"#) {
            let a = Int(g[1]) ?? 0, b = Int(g[2]) ?? 0, y = Int(g[3]) ?? 0
            add(y: y, m: b, d: a)
            add(y: y, m: a, d: b)
        } else if let g = text.rxGroups(#"(?<![0-9])([0-9]{1,2})[-/.]([0-9]{1,2})[-/.]([0-9]{2})(?![0-9])"#) {
            let a = Int(g[1]) ?? 0, b = Int(g[2]) ?? 0, c = Int(g[3]) ?? 0
            add(y: 2000 + c, m: b, d: a)   // dd/mm/yy (most Saudi banks)
            add(y: 2000 + a, m: b, d: c)   // yy-mm-dd
            add(y: 2000 + c, m: a, d: b)   // mm/dd/yy
        }

        var hour: Int?
        var minute = 0
        if let g = text.rxGroups(#"(?<![0-9])([0-9]{1,2}):([0-9]{2})(?::([0-9]{2}))?(?:\s*(am|pm|ص|م)(?![\p{L}]))?"#) {
            var h = Int(g[1]) ?? 0
            minute = Int(g[2]) ?? 0
            let ampm = g[4].lowercased()
            if ampm == "pm" || ampm == "م" { if h < 12 { h += 12 } }
            if (ampm == "am" || ampm == "ص") && h == 12 { h = 0 }
            if (0...23).contains(h) && (0...59).contains(minute) { hour = h }
        }

        if candidates.isEmpty {
            guard let h = hour else { return nil }
            var comps = cal.dateComponents([.year, .month, .day], from: reference)
            comps.hour = h
            comps.minute = minute
            guard var d = cal.date(from: comps) else { return nil }
            if d > reference.addingTimeInterval(300) { d = cal.date(byAdding: .day, value: -1, to: d) ?? d }
            return d
        }

        var best: Date?
        var bestDistance = Double.greatestFiniteMagnitude
        for var c in candidates {
            c.hour = hour ?? 12
            c.minute = hour == nil ? 0 : minute
            guard let d = cal.date(from: c) else { continue }
            // The parsed day must be a real calendar day (no 31 Feb rolling over).
            let check = cal.dateComponents([.year, .month, .day], from: d)
            guard check.year == c.year, check.month == c.month, check.day == c.day else { continue }
            if d > reference.addingTimeInterval(36 * 3600) { continue }
            let distance = abs(d.timeIntervalSince(reference))
            if distance < bestDistance {
                bestDistance = distance
                best = d
            }
        }
        return best
    }
}
