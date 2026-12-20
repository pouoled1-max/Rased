import Foundation

// Assigns a category to a transaction from its kind and merchant, and produces a clean merchant name.
// Pure Foundation (tested in tools/ParserTests together with SMSParser).

enum Cat {
    // Spending
    static let food = "food"
    static let coffee = "coffee"
    static let delivery = "delivery"
    static let groceries = "groceries"
    static let fuel = "fuel"
    static let transport = "transport"
    static let car = "car"
    static let shopping = "shopping"
    static let online = "online"
    static let home = "home"
    static let bills = "bills"
    static let telecom = "telecom"
    static let subscriptions = "subscriptions"
    static let health = "health"
    static let sports = "sports"
    static let personal = "personal"
    static let education = "education"
    static let entertainment = "entertainment"
    static let travel = "travel"
    static let government = "government"
    static let family = "family"
    static let gifts = "gifts"
    static let charity = "charity"
    static let transfers = "transfers"
    static let cash = "cash"
    static let fees = "fees"
    static let loans = "loans"
    static let other = "other"
    // Money in
    static let salary = "salary"
    static let transferIn = "transferIn"
    static let refund = "refund"
    static let otherIncome = "otherIncome"
    // Between own accounts
    static let internalMove = "internal"
}

struct BrandRule {
    let pattern: String
    let category: String
    let display: String?
}

enum Categorizer {

    /// Ordered: first match wins. Patterns run on the folded (lower-cased) merchant name.
    static let brands: [BrandRule] = [
        // Wallets / own money
        BrandRule(pattern: #"stc ?pay|stc ?bank|stcpay"#, category: Cat.internalMove, display: "STC Bank"),
        BrandRule(pattern: #"\bbarq\b|(?<![\p{L}])برق(?![\p{L}])"#, category: Cat.internalMove, display: "Barq"),
        BrandRule(pattern: #"urpay|يور ?باي"#, category: Cat.internalMove, display: "urpay"),
        BrandRule(pattern: #"tiqmo|تكمو"#, category: Cat.internalMove, display: "tiqmo"),
        BrandRule(pattern: #"alinma ?pay"#, category: Cat.internalMove, display: "alinma pay"),
        // Coffee
        BrandRule(pattern: #"starbucks|ستاربكس"#, category: Cat.coffee, display: "Starbucks"),
        BrandRule(pattern: #"barns|بارنز"#, category: Cat.coffee, display: "Barn's"),
        BrandRule(pattern: #"dr\.? ?cafe|دكتور كيف"#, category: Cat.coffee, display: "Dr.Cafe"),
        BrandRule(pattern: #"dunkin|دانكن"#, category: Cat.coffee, display: "Dunkin'"),
        BrandRule(pattern: #"tim hortons|تيم هورتنز"#, category: Cat.coffee, display: "Tim Hortons"),
        BrandRule(pattern: #"costa"#, category: Cat.coffee, display: "Costa Coffee"),
        BrandRule(pattern: #"half million|هاف مليون"#, category: Cat.coffee, display: "Half Million"),
        BrandRule(pattern: #"elixir bunn|الكسير"#, category: Cat.coffee, display: "Elixir Bunn"),
        BrandRule(pattern: #"\bkyan\b|(?<![\p{L}])كيان(?![\p{L}])"#, category: Cat.coffee, display: "Kyan"),
        BrandRule(pattern: #"overdose|اوفردوز"#, category: Cat.coffee, display: "Overdose"),
        BrandRule(pattern: #"%arabica|arabica"#, category: Cat.coffee, display: "% Arabica"),
        BrandRule(pattern: #"cafe|caf[eé]|coffee|كوفي|قهوه|مقهي|مقاهي|كافيه|كافي|roaster|espresso|\bbrew|محمصه"#, category: Cat.coffee, display: nil),
        // Delivery apps
        BrandRule(pattern: #"hunger ?station|هنقرستيشن|هنقر"#, category: Cat.delivery, display: "HungerStation"),
        BrandRule(pattern: #"jahez|جاهز"#, category: Cat.delivery, display: "Jahez"),
        BrandRule(pattern: #"mrsool|مرسول"#, category: Cat.delivery, display: "Mrsool"),
        BrandRule(pattern: #"keeta|كيتا"#, category: Cat.delivery, display: "Keeta"),
        BrandRule(pattern: #"chefz|الشفز"#, category: Cat.delivery, display: "The Chefz"),
        BrandRule(pattern: #"to ?you\b|تويو"#, category: Cat.delivery, display: "ToYou"),
        BrandRule(pattern: #"talabat|طلبات"#, category: Cat.delivery, display: "Talabat"),
        BrandRule(pattern: #"careem ?food|careem ?quik"#, category: Cat.delivery, display: "Careem"),
        // Groceries
        BrandRule(pattern: #"ninja|نينجا"#, category: Cat.groceries, display: "Ninja"),
        BrandRule(pattern: #"\bnana\b|نعناع"#, category: Cat.groceries, display: "Nana"),
        BrandRule(pattern: #"panda|بنده|هايبر بنده"#, category: Cat.groceries, display: "Panda"),
        BrandRule(pattern: #"tamimi|التميمي"#, category: Cat.groceries, display: "Tamimi"),
        BrandRule(pattern: #"danube|الدانوب"#, category: Cat.groceries, display: "Danube"),
        BrandRule(pattern: #"othaim|العثيم"#, category: Cat.groceries, display: "Al Othaim"),
        BrandRule(pattern: #"carrefour|كارفور"#, category: Cat.groceries, display: "Carrefour"),
        BrandRule(pattern: #"lulu|لولو"#, category: Cat.groceries, display: "LuLu"),
        BrandRule(pattern: #"nesto|نستو"#, category: Cat.groceries, display: "Nesto"),
        BrandRule(pattern: #"bindawood|بن داود"#, category: Cat.groceries, display: "BinDawood"),
        BrandRule(pattern: #"manuel|مانويل"#, category: Cat.groceries, display: "Manuel"),
        BrandRule(pattern: #"farm superstore|اسواق المزرعه"#, category: Cat.groceries, display: "Farm"),
        BrandRule(pattern: #"super ?market|سوبر ?ماركت|hyper|هايبر|baqala|بقاله|تموينات|اسواق|\bmarket\b|ماركت|grocery|minimarket"#, category: Cat.groceries, display: nil),
        // Restaurants
        BrandRule(pattern: #"mc ?donald|mac ?donald|ماكدونالدز|ماكدونالد"#, category: Cat.food, display: "McDonald's"),
        BrandRule(pattern: #"albaik|al baik|البيك"#, category: Cat.food, display: "Al Baik"),
        BrandRule(pattern: #"\bkfc\b|كنتاكي"#, category: Cat.food, display: "KFC"),
        BrandRule(pattern: #"kudu|كودو"#, category: Cat.food, display: "Kudu"),
        BrandRule(pattern: #"hardee|هارديز"#, category: Cat.food, display: "Hardee's"),
        BrandRule(pattern: #"herfy|هرفي"#, category: Cat.food, display: "Herfy"),
        BrandRule(pattern: #"burger king|برجر كنج"#, category: Cat.food, display: "Burger King"),
        BrandRule(pattern: #"shawarmer|شاورمر"#, category: Cat.food, display: "Shawarmer"),
        BrandRule(pattern: #"maestro"#, category: Cat.food, display: "Maestro Pizza"),
        BrandRule(pattern: #"domino|دومينوز"#, category: Cat.food, display: "Domino's"),
        BrandRule(pattern: #"papa ?john"#, category: Cat.food, display: "Papa John's"),
        BrandRule(pattern: #"little caesar"#, category: Cat.food, display: "Little Caesars"),
        BrandRule(pattern: #"subway|صب واي"#, category: Cat.food, display: "Subway"),
        BrandRule(pattern: #"five guys"#, category: Cat.food, display: "Five Guys"),
        BrandRule(pattern: #"shake shack"#, category: Cat.food, display: "Shake Shack"),
        BrandRule(pattern: #"krispy|كرسبي"#, category: Cat.food, display: "Krispy Kreme"),
        BrandRule(pattern: #"restaurant|مطعم|مطاعم|burger|برجر|pizza|بيتزا|shawarma|شاورما|grill|مشويات|steak|sushi|سوشي|kitchen|مطبخ|bistro|diner|mandi|مندي|bukhari|بخاري|kabab|كباب|falafel|فلافل|bakery|مخبز|مخابز|حلويات|sweets|donut|دونات|broast|بروست|fatayer|فطاير|معجنات|food"#, category: Cat.food, display: nil),
        // Fuel
        BrandRule(pattern: #"aldrees|al drees|الدريس"#, category: Cat.fuel, display: "Aldrees"),
        BrandRule(pattern: #"sasco|ساسكو"#, category: Cat.fuel, display: "SASCO"),
        BrandRule(pattern: #"naft|نفط"#, category: Cat.fuel, display: "NAFT"),
        BrandRule(pattern: #"sahel|ساهل"#, category: Cat.fuel, display: "Sahel"),
        BrandRule(pattern: #"\bmedian\b|ميديان"#, category: Cat.fuel, display: "Median"),
        BrandRule(pattern: #"petrol|بنزين|وقود|gas station|fuel|محطه|محطات|petromin|بترومين"#, category: Cat.fuel, display: nil),
        // Transport
        BrandRule(pattern: #"uber|اوبر"#, category: Cat.transport, display: "Uber"),
        BrandRule(pattern: #"careem"#, category: Cat.transport, display: "Careem"),
        BrandRule(pattern: #"\bbolt\b|بولت"#, category: Cat.transport, display: "Bolt"),
        BrandRule(pattern: #"jeeny|جيني"#, category: Cat.transport, display: "Jeeny"),
        BrandRule(pattern: #"riyadh metro|\bdarb\b|(?<![\p{L}])درب(?![\p{L}])|metro|مترو|saptco|سابتكو|riyadh bus|حافلات"#, category: Cat.transport, display: nil),
        BrandRule(pattern: #"taxi|تاكسي|parking|مواقف|mawaqif|valet"#, category: Cat.transport, display: nil),
        // Car
        BrandRule(pattern: #"\bnajm\b|(?<![\p{L}])نجم(?![\p{L}])"#, category: Cat.car, display: "Najm"),
        BrandRule(pattern: #"car wash|غسيل سيارات|مغسله سيارات|tire|tyre|كفرات|اطارات|workshop|ورشه|قطع غيار|spare parts|\bauto\b|سيارات|toyota|تويوتا|abdul latif jameel|عبداللطيف جميل|تأمين سيارات"#, category: Cat.car, display: nil),
        // Subscriptions & digital
        BrandRule(pattern: #"netflix|نتفلكس"#, category: Cat.subscriptions, display: "Netflix"),
        BrandRule(pattern: #"shahid|شاهد"#, category: Cat.subscriptions, display: "Shahid"),
        BrandRule(pattern: #"\bosn\b"#, category: Cat.subscriptions, display: "OSN+"),
        BrandRule(pattern: #"spotify|سبوتيفاي"#, category: Cat.subscriptions, display: "Spotify"),
        BrandRule(pattern: #"anghami|انغامي"#, category: Cat.subscriptions, display: "Anghami"),
        BrandRule(pattern: #"apple\.com|itunes|icloud|apple services|apple bill"#, category: Cat.subscriptions, display: "Apple"),
        BrandRule(pattern: #"youtube"#, category: Cat.subscriptions, display: "YouTube"),
        BrandRule(pattern: #"disney"#, category: Cat.subscriptions, display: "Disney+"),
        BrandRule(pattern: #"prime video|amazon prime|primevideo"#, category: Cat.subscriptions, display: "Prime Video"),
        BrandRule(pattern: #"starz"#, category: Cat.subscriptions, display: "STARZPLAY"),
        BrandRule(pattern: #"openai|chatgpt"#, category: Cat.subscriptions, display: "ChatGPT"),
        BrandRule(pattern: #"anthropic|claude\.ai|\bclaude\b"#, category: Cat.subscriptions, display: "Claude"),
        BrandRule(pattern: #"google"#, category: Cat.subscriptions, display: "Google"),
        BrandRule(pattern: #"microsoft|xbox game pass"#, category: Cat.subscriptions, display: "Microsoft"),
        BrandRule(pattern: #"adobe|canva|notion|github|dropbox|figma|duolingo|elsa|grammarly|watchit|\btod\b"#, category: Cat.subscriptions, display: nil),
        // Gaming & fun
        BrandRule(pattern: #"playstat|playstation|\bpsn\b|sony interactive"#, category: Cat.entertainment, display: "PlayStation"),
        BrandRule(pattern: #"steam|valve"#, category: Cat.entertainment, display: "Steam"),
        BrandRule(pattern: #"nintendo|xbox|epic games|riot|pubg|midasbuy|razer gold|codashop|jawaker|جواكر"#, category: Cat.entertainment, display: nil),
        BrandRule(pattern: #"\bvox\b|muvi|موفي|\bamc\b|empire cinema|reel cinema|cinema|سينما"#, category: Cat.entertainment, display: nil),
        BrandRule(pattern: #"webook|ويبوك|platinumlist|ticket|تذاكر|تذكره|boulevard|بوليفارد|riyadh season|موسم الرياض|bowling|بولينج|sky ?zone|sparkys|snow city|ملاهي|ترفيه|\bfun\b"#, category: Cat.entertainment, display: nil),
        // Telecom
        BrandRule(pattern: #"\bstc\b|اس تي سي|الاتصالات السعوديه|saudi telecom"#, category: Cat.telecom, display: "stc"),
        BrandRule(pattern: #"mobily|موبايلي"#, category: Cat.telecom, display: "Mobily"),
        BrandRule(pattern: #"\bzain\b|(?<![\p{L}])زين(?![\p{L}])"#, category: Cat.telecom, display: "Zain"),
        BrandRule(pattern: #"virgin mobile|lebara|ليبارا|salam mobile|redbull mobile|friendi|فريندي|\bsawa\b|(?<![\p{L}])سوا(?![\p{L}])"#, category: Cat.telecom, display: nil),
        // Online shopping
        BrandRule(pattern: #"amazon|امازون"#, category: Cat.online, display: "Amazon"),
        BrandRule(pattern: #"\bnoon\b|(?<![\p{L}])نون(?![\p{L}])"#, category: Cat.online, display: "noon"),
        BrandRule(pattern: #"shein|شي ان"#, category: Cat.online, display: "SHEIN"),
        BrandRule(pattern: #"temu|تيمو"#, category: Cat.online, display: "Temu"),
        BrandRule(pattern: #"aliexpress|alibaba"#, category: Cat.online, display: "AliExpress"),
        BrandRule(pattern: #"namshi|نمشي"#, category: Cat.online, display: "Namshi"),
        BrandRule(pattern: #"trendyol|ترينديول"#, category: Cat.online, display: "Trendyol"),
        BrandRule(pattern: #"iherb|اي هيرب"#, category: Cat.online, display: "iHerb"),
        BrandRule(pattern: #"\bsalla\b|(?<![\p{L}])سله(?![\p{L}])|\bzid\b|(?<![\p{L}])زد(?![\p{L}])|6thstreet|ounass|farfetch|ebay|\.com\b|\.sa\b|online|store\.|متجر"#, category: Cat.online, display: nil),
        // Shopping
        BrandRule(pattern: #"jarir|جرير"#, category: Cat.shopping, display: "Jarir"),
        BrandRule(pattern: #"\bextra\b|اكسترا"#, category: Cat.shopping, display: "eXtra"),
        BrandRule(pattern: #"apple store|apple riyadh|apple kingdom"#, category: Cat.shopping, display: "Apple Store"),
        BrandRule(pattern: #"centrepoint|centerpoint|سنتربوينت"#, category: Cat.shopping, display: "Centrepoint"),
        BrandRule(pattern: #"\bzara\b|زارا|h ?& ?m|nike|نايكي|adidas|اديداس|defacto|ديفاكتو|redtag|red tag|ريد تاغ|lc waikiki|american eagle|max fashion|splash|سبلاش|bershka|pull ?& ?bear|massimo|mango|uniqlo|خياط|tailor|اقمشه|ملابس|fashion|shoes|احذيه|عبايات|abaya"#, category: Cat.shopping, display: nil),
        BrandRule(pattern: #"virgin megastore|mall|مول|city cent|hamleys|toys|العاب|الكترونيات|electronics|mobile shop|جوالات"#, category: Cat.shopping, display: nil),
        // Home
        BrandRule(pattern: #"ikea|ايكيا"#, category: Cat.home, display: "IKEA"),
        BrandRule(pattern: #"\bsaco\b|ساكو"#, category: Cat.home, display: "SACO"),
        BrandRule(pattern: #"home ?cent|هوم سنتر|home ?box|abyat|ابيات|pan emirates|true value|ace hardware|furniture|اثاث|مفروشات|ejar|ايجار|\brent\b|صيانه|maintenance|سباكه|كهربائي|laundry|مغسله|dry ?clean|كوي|نظافه|cleaning"#, category: Cat.home, display: nil),
        // Health
        BrandRule(pattern: #"nahdi|النهدي"#, category: Cat.health, display: "Nahdi"),
        BrandRule(pattern: #"dawaa|الدواء"#, category: Cat.health, display: "Al-Dawaa"),
        BrandRule(pattern: #"whites|وايتس"#, category: Cat.health, display: "Whites"),
        BrandRule(pattern: #"pharma|صيدلي|hospital|مستشفي|clinic|عياده|عيادات|medical|طبي|dental|اسنان|\blab\b|مختبر|optic|نظارات|magrabi|مغربي|habib|الحبيب|dallah|دله|mouwasat|المواساه|bupa|بوبا|seha|صحه"#, category: Cat.health, display: nil),
        // Sports
        BrandRule(pattern: #"fitness time|وقت اللياقه|leejam|body ?masters|بودي ماسترز|armah|oxygen gym|gym|جيم|fitness|نادي|padel|بادل|playtomic|decathlon|ديكاثلون|sun ?& ?sand|صن اند ساند|sports?\b|رياضه"#, category: Cat.sports, display: nil),
        // Personal care
        BrandRule(pattern: #"barber|حلاق|حلاقه|salon|صالون|\bspa\b|سبا|perfume|عطور|عطر|arabian oud|العربيه للعود|abdul samad|عبدالصمد|ajmal|rasasi|الرصاصي|sephora|سيفورا|faces|فيسز|nice ?one|نايس ون|golden scent|قولدن سنت|cosmetic|تجميل"#, category: Cat.personal, display: nil),
        // Education
        BrandRule(pattern: #"university|جامعه|school|مدرسه|course|دوره|udemy|coursera|edraak|ادراك|british council|\bidp\b|ielts|pearson|prometric|nremt|kaplan|library|مكتبه|كتب|bookstore"#, category: Cat.education, display: nil),
        // Travel
        BrandRule(pattern: #"flynas|طيران ناس"#, category: Cat.travel, display: "flynas"),
        BrandRule(pattern: #"flyadeal|طيران اديل"#, category: Cat.travel, display: "flyadeal"),
        BrandRule(pattern: #"saudia|السعوديه للطيران|الخطوط السعوديه"#, category: Cat.travel, display: "Saudia"),
        BrandRule(pattern: #"almosafer|mosafer|المسافر"#, category: Cat.travel, display: "Almosafer"),
        BrandRule(pattern: #"booking\.com|bkg\*|agoda|expedia|airbnb|tajawal|wego|trip\.com|klook|getyourguide|airline|airways|طيران|hotel|فندق|فنادق|marriott|hilton|hyatt|radisson|movenpick|sheraton|ihg|haramain|الحرمين|sar railway|قطار|شقق مفروشه"#, category: Cat.travel, display: nil),
        // Government
        BrandRule(pattern: #"absher|ابشر|\bmoi\b|وزاره الداخليه|muroor|المرور|مخالف|violation|saher|ساهر|jawazat|الجوازات|najiz|ناجز|balady|منصه بلدي|\bgosi\b|qiwa|منصه قوي|musaned|مساند|zatca|زاتكا|حكومي|government"#, category: Cat.government, display: nil),
        // Bills
        BrandRule(pattern: #"electric|كهرباء|\bsec\b|nwc|المياه|مياه|water|marafiq|مرافق|insurance|تامين|tawuniya|التعاونيه|medgulf"#, category: Cat.bills, display: nil),
        // Installments / BNPL
        BrandRule(pattern: #"tabby|تابي"#, category: Cat.loans, display: "Tabby"),
        BrandRule(pattern: #"tamara|تمارا"#, category: Cat.loans, display: "Tamara"),
        BrandRule(pattern: #"mispay|madfu|مدفوع|spotii|postpay|تمويل|قسط"#, category: Cat.loans, display: nil),
        // Charity & gifts
        BrandRule(pattern: #"ehsan|(?<![\p{L}])احسان(?![\p{L}])|\bjood\b|(?<![\p{L}])جود(?![\p{L}])|charity|خيري|خيريه|جمعيه|صدقه|زكاه|zakat|تبرع|donat|forajat|فرجت"#, category: Cat.charity, display: nil),
        BrandRule(pattern: #"floward|فلاورد|flower|(?<![\p{L}])ورد(?![\p{L}])|زهور|floral|gift|هدايا|هديه|bouquet"#, category: Cat.gifts, display: nil),
    ]

    /// Category from the transaction kind, then the merchant name, then the SMS text.
    static func category(kind: TxKind, counterparty: String?, text: String) -> String {
        switch kind {
        case .salary: return Cat.salary
        case .transferIn: return Cat.transferIn
        case .refund: return Cat.refund
        case .deposit, .otherIn: return Cat.otherIncome
        case .walletTopUp, .ownTransfer, .cardPayment: return Cat.internalMove
        case .withdrawal: return Cat.cash
        case .fee: return Cat.fees
        case .loanPayment:
            return Cat.loans
        case .transferOut:
            return Cat.transfers
        case .bill:
            if let cp = counterparty, let rule = brand(for: cp) { return rule.category }
            if let rule = brand(for: text, skipGeneric: true) { return rule.category }
            return Cat.bills
        case .purchase, .onlinePurchase, .otherOut:
            if let cp = counterparty, let rule = brand(for: cp) { return rule.category }
            if let rule = brand(for: text, skipGeneric: true) { return rule.category }
            return kind == .onlinePurchase ? Cat.online : Cat.other
        }
    }

    static func brand(for name: String, skipGeneric: Bool = false) -> BrandRule? {
        let f = SMSParser.fold(name)
        for rule in brands {
            if skipGeneric && (rule.display == nil || rule.category == Cat.internalMove) { continue }
            if f.rxMatches(rule.pattern) { return rule }
        }
        return nil
    }

    static let placeWords: Set<String> = ["RIYADH", "RIYAD", "JEDDAH", "JEDDA", "DAMMAM", "KHOBAR", "ALKHOBAR", "DHAHRAN", "MAKKAH",
                                          "MECCA", "MADINAH", "MEDINA", "ABHA", "TAIF", "BURAYDAH", "QASSIM", "TABUK", "HAIL", "JAZAN",
                                          "NAJRAN", "JUBAIL", "KHARJ", "KSA", "SA", "SAU", "SAUDI", "ARABIA", "RUH", "JED", "DMM",
                                          "BRANCH", "BR", "CO", "LLC", "LTD", "EST", "COMPANY", "الرياض", "جده", "الدمام", "الخبر", "مكه",
                                          "المدينه", "فرع", "شركه", "موسسه"]

    /// "MCDONALDS 1234 RIYADH SA" → "McDonald's"; "AL NAKHEEL BAKERY 12" → "Al Nakheel Bakery".
    static func displayName(_ raw: String?) -> String {
        guard let raw, !raw.trimmed.isEmpty else { return "" }
        if let rule = brand(for: raw), let display = rule.display { return display }
        var words = raw.replacingOccurrences(of: "*", with: " ")
            .replacingOccurrences(of: "_", with: " ")
            .components(separatedBy: CharacterSet.whitespaces)
            .filter { !$0.isEmpty }
        // Drop trailing branch numbers and city / country words.
        while let last = words.last, words.count > 1,
              placeWords.contains(SMSParser.fold(last).uppercased()) || last.rxMatches(#"^[#0-9\-./]+$"#) {
            words.removeLast()
        }
        words = words.filter { !$0.rxMatches(#"^[#0-9]{3,}$"#) }
        let titled = words.map { w -> String in
            guard w.rxMatches(#"^[A-Za-z'&.\-]+$"#) else { return w }
            if w.count <= 3 && w == w.uppercased() && w.rxMatches(#"^[A-Z]{2,3}$"#) && !["AL", "EL"].contains(w) { return w }
            return w.prefix(1).uppercased() + w.dropFirst().lowercased()
        }
        var name = titled.joined(separator: " ")
        if name.count > 30 { name = String(name.prefix(30)).trimmed }
        return name.isEmpty ? raw.trimmed : name
    }

    /// Stable key used to remember a user's choice for a merchant.
    static func merchantKey(_ raw: String?) -> String {
        guard let raw, !raw.trimmed.isEmpty else { return "" }
        if let rule = brand(for: raw), let display = rule.display { return display.uppercased() }
        let words = SMSParser.fold(raw).uppercased()
            .replacingOccurrences(of: "*", with: " ")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty && !$0.rxMatches(#"^[0-9]+$"#) && !placeWords.contains($0) }
        return words.prefix(2).joined()
    }
}
