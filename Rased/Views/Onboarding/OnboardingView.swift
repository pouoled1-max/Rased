import SwiftUI

struct RasedLogo: View {
    var size: CGFloat = 96

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                .fill(LinearGradient(colors: Theme.heroColors, startPoint: .bottomLeading, endPoint: .topTrailing))
            Circle()
                .trim(from: 0.0, to: 0.78)
                .stroke(.white, style: StrokeStyle(lineWidth: size * 0.085, lineCap: .round))
                .rotationEffect(.degrees(130))
                .frame(width: size * 0.56, height: size * 0.56)
            Circle().fill(Color(hex: "#7CF5CF")).frame(width: size * 0.15, height: size * 0.15)
        }
        .frame(width: size, height: size)
        .shadow(color: Color(hex: "#063F33").opacity(0.3), radius: size * 0.12, y: size * 0.06)
    }
}

struct OnboardingView: View {
    @Environment(Store.self) private var store
    @State private var page = 0
    @State private var name = ""
    @State private var payday = 27
    @State private var income: Double = 0
    @State private var budget: Double = 3000
    @State private var notificationsAllowed = false
    @State private var showGuide = false

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                welcome.tag(0)
                paydayPage.tag(1)
                budgetPage.tag(2)
                alertsPage.tag(3)
                connectPage.tag(4)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut, value: page)

            HStack(spacing: 6) {
                ForEach(0..<5, id: \.self) { i in
                    Capsule().fill(i == page ? Theme.brand : Theme.stroke).frame(width: i == page ? 22 : 8, height: 8)
                }
            }
            .padding(.bottom, 14)

            Button {
                if page < 4 { page += 1 } else { finish() }
            } label: {
                Text(page < 4 ? T("التالي", "Next") : T("ابدأ مع راصد", "Start using Rased"))
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .background(Theme.bg.ignoresSafeArea())
        .sheet(isPresented: $showGuide) { NavigationStack { SMSGuideView() } }
        .onAppear {
            name = store.settings.myName
            payday = store.settings.payday
            budget = store.settings.monthlyBudget
            income = store.settings.expectedIncome
        }
    }

    func finish() {
        store.settings.myName = name.trimmed
        store.settings.payday = payday
        store.settings.expectedIncome = income
        store.settings.monthlyBudget = budget
        store.settings.onboarded = true
        store.saveNow()
    }

    // MARK: Pages

    var welcome: some View {
        ScrollView {
            VStack(spacing: 22) {
                RasedLogo(size: 104).padding(.top, 40)
                VStack(spacing: 8) {
                    Text(T("راصد", "Rased")).font(.system(size: 40, weight: .heavy, design: .rounded))
                    Text(T("يرصد كل ريال يطلع ويدخل من حساباتك، من رسائل البنك مباشرة.", "Tracks every riyal in and out of your accounts, straight from your bank SMS."))
                        .font(.title3).multilineTextAlignment(.center).foregroundStyle(Theme.muted)
                }
                VStack(spacing: 14) {
                    feature("message.badge.waveform.fill", Theme.brand, T("تسجيل تلقائي", "Automatic"), T("كل رسالة بنك تتحول لعملية مصنفة", "Every bank SMS becomes a categorized transaction"))
                    feature("sun.max.fill", Theme.warn, T("ميزانية كل يوم", "A budget for each day"), T("رسالة كل صباح: كم تقدر تصرف اليوم", "Each morning: what you can spend today"))
                    feature("chart.pie.fill", Color(hex: "#EC4899"), T("وين تروح فلوسك", "Where it goes"), T("أقسام، تجار، أيام وأوقات صرفك", "Categories, merchants, days and hours"))
                    feature("calendar.badge.clock", Theme.commit, T("التزاماتك وأهدافك", "Bills and goals"), T("فواتير، أقساط تابي وتمارا، اشتراكات، ادخار", "Bills, Tabby/Tamara, subscriptions, savings"))
                    feature("lock.shield.fill", Color(hex: "#0EA5E9"), T("خصوصية كاملة", "Fully private"), T("بياناتك في جوالك فقط", "Your data stays on your phone"))
                }
                .padding(.horizontal, 4)
                HStack(spacing: 10) {
                    langChip("العربية", .ar)
                    langChip("English", .en)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
    }

    func langChip(_ title: String, _ lang: AppLanguage) -> some View {
        Button { store.settings.language = lang } label: {
            Text(title).font(.subheadline.weight(.semibold))
                .padding(.horizontal, 18).padding(.vertical, 9)
                .background(store.settings.language == lang ? Theme.brand : Theme.card, in: Capsule())
                .foregroundStyle(store.settings.language == lang ? Color.white : Color.primary)
                .overlay(Capsule().stroke(Theme.stroke))
        }
    }

    func feature(_ symbol: String, _ color: Color, _ title: String, _ text: String) -> some View {
        HStack(spacing: 14) {
            SymbolBadge(symbol: symbol, color: color, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(Theme.muted)
            }
            Spacer()
        }
    }

    func pageHeader(_ symbol: String, _ title: String, _ text: String) -> some View {
        VStack(spacing: 12) {
            SymbolBadge(symbol: symbol, color: Theme.brand, size: 72).padding(.top, 36)
            Text(title).font(.title.weight(.bold)).multilineTextAlignment(.center)
            Text(text).font(.body).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
        }
    }

    var paydayPage: some View {
        ScrollView {
            VStack(spacing: 22) {
                pageHeader("calendar", T("متى ينزل راتبك أو مكافأتك؟", "When does your salary land?"),
                           T("راصد يقسم شهرك من راتب لراتب، مو من أول الشهر.", "Rased runs your month payday to payday, not calendar month."))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
                    ForEach(1...28, id: \.self) { d in
                        Button { payday = d } label: {
                            Text("\(d)").font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 40)
                                .background(payday == d ? Theme.brand : Theme.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .foregroundStyle(payday == d ? Color.white : Color.primary)
                        }
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
                TextField(T("اسمك (اختياري)", "Your name (optional)"), text: $name)
                    .padding(14)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                Text(T("الاسم يساعد راصد يعرف التحويلات اللي بين حساباتك (لنفسك) وما يحسبها مصروف.", "Your name helps Rased spot transfers to yourself so they aren't counted as spending."))
                    .font(.caption).foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 24)
        }
    }

    var budgetPage: some View {
        ScrollView {
            VStack(spacing: 20) {
                pageHeader("target", T("كم تبي تصرف بالشهر؟", "How much do you want to spend a month?"),
                           T("هذا للمصاريف اليومية (أكل، قهوة، بنزين، تسوق). الإيجار والأقساط تضيفها كالتزامات بعدين.", "This is for everyday spending (food, coffee, fuel, shopping). Add rent and installments as commitments later."))
                VStack(spacing: 0) {
                    AmountField(title: T("دخلك الشهري (اختياري)", "Monthly income (optional)"), value: $income).padding(14)
                    Divider()
                    AmountField(title: T("ميزانية الصرف", "Spending budget"), value: $budget).padding(14)
                }
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                if budget > 0 {
                    HStack(spacing: 12) {
                        SymbolBadge(symbol: "sun.max.fill", color: Theme.warn)
                        Text(T("يعني تقريباً \(Fmt.money(budget / 30, decimals: 0)) كل يوم. لو وفرت يوم، يزيد اللي بعده.",
                               "About \(Fmt.money(budget / 30, decimals: 0)) a day. Save one day and the next gets more."))
                            .font(.subheadline)
                        Spacer()
                    }
                    .padding(14)
                    .background(Theme.warn.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                if income > 0 {
                    Button(T("اقترح لي ميزانية (٧٠٪ من الدخل)", "Suggest one (70% of income)")) { budget = (income * 0.7).rounded() }
                        .font(.subheadline.weight(.semibold)).tint(Theme.brand)
                }
            }
            .padding(.horizontal, 24)
        }
    }

    var alertsPage: some View {
        ScrollView {
            VStack(spacing: 20) {
                pageHeader("bell.badge.fill", T("خلّ راصد يكلمك", "Let Rased keep you posted"),
                           T("بدون الإشعارات ما توصلك رسالة الصباح ولا تنبيهات الصرف.", "Without notifications you won't get the morning message or spending alerts."))
                VStack(alignment: .leading, spacing: 12) {
                    sample(T("☀️ ميزانيتك اليوم 145 ر.س", "☀️ Today's budget: SAR 145"), T("أمس صرفت 210 ر.س · الراتب بعد 6 أيام · STC بكرة", "Yesterday SAR 210 · payday in 6 days · STC tomorrow"))
                    sample(T("−23 ر.س · Half Million · قهوة", "−SAR 23 · Half Million · Coffee"), T("باقي لك اليوم 122 ر.س · باقي الدورة 1,240 ر.س", "Left today SAR 122 · cycle SAR 1,240"))
                    sample(T("قربت تخلص ميزانية التوصيل", "Delivery budget almost used"), T("باقي 60 ر.س من 400 ر.س", "SAR 60 left of 400"))
                }
                Button {
                    Notifier.requestPermission { ok in notificationsAllowed = ok }
                } label: {
                    Label(notificationsAllowed ? T("تم السماح ✓", "Allowed ✓") : T("السماح بالإشعارات", "Allow notifications"), systemImage: "bell.fill")
                        .font(.headline)
                        .padding(.horizontal, 20).padding(.vertical, 12)
                        .background(Theme.brand.opacity(0.14), in: Capsule())
                        .foregroundStyle(Theme.brand)
                }
            }
            .padding(.horizontal, 24)
        }
    }

    func sample(_ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            RasedLogo(size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.bold))
                Text(body).font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer()
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    var connectPage: some View {
        ScrollView {
            VStack(spacing: 20) {
                pageHeader("message.badge.waveform.fill", T("آخر خطوة: اربط رسائل البنك", "Last step: connect bank SMS"),
                           T("أتمتة بسيطة في تطبيق «الاختصارات» تسويها مرة وحدة (دقيقتين)، وبعدها كل رسالة بنك تنضاف لحالها.",
                             "A one-time Shortcuts automation (two minutes); after that every bank SMS adds itself."))
                Button { showGuide = true } label: {
                    Label(T("اعرض الخطوات", "Show me how"), systemImage: "list.number")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.brand, lineWidth: 1.5))
                }
                Text(T("تقدر ترجع للخطوات من الإعدادات ← ربط رسائل البنك. وتقدر تلصق رسائلك القديمة من زر (+).",
                       "You'll find the steps in Settings → Connect bank SMS. Paste older messages from the (+) button."))
                    .font(.footnote).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
        }
    }
}
