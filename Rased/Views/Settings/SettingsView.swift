import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(Store.self) private var store
    @State private var path: [SettingsRoute] = []

    enum SettingsRoute: Hashable { case guide, playground, inbox, accounts, categories, rules, data, widgets, notifications }

    var body: some View {
        @Bindable var store = store
        NavigationStack(path: $path) {
            Form {
                Section {
                    NavigationLink(value: SettingsRoute.guide) {
                        row("message.badge.waveform.fill", Theme.brand, T("ربط رسائل البنك", "Connect bank SMS"),
                            T("خطوات أتمتة الاختصارات", "Shortcuts automation steps"))
                    }
                    NavigationLink(value: SettingsRoute.playground) {
                        row("text.viewfinder", Color(hex: "#0EA5E9"), T("جرّب قراءة رسالة", "Test a message"), T("الصق رسالة وشوف وش يفهم راصد", "Paste one and see what Rased reads"))
                    }
                    NavigationLink(value: SettingsRoute.inbox) {
                        HStack {
                            row("envelope.badge.fill", Theme.warn, T("رسائل للمراجعة", "Messages to review"), T("رسائل ما قدر يقرأها", "Messages it couldn't read"))
                            if !store.inbox.isEmpty { Pill(text: "\(store.inbox.count)", color: Theme.warn, filled: true) }
                        }
                    }
                } header: { Text(T("الرسائل", "Messages")) }
                .listRowBackground(Theme.card)

                Section(T("الميزانية", "Budget")) {
                    HStack {
                        Text(T("ميزانية الصرف", "Spending budget"))
                        Spacer()
                        TextField("0", value: $store.settings.monthlyBudget, format: .number)
                            .keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 110)
                            .font(.body.weight(.semibold).monospacedDigit())
                        Text(Fmt.currency).foregroundStyle(Theme.muted)
                    }
                    Picker(T("يوم نزول الراتب", "Payday"), selection: $store.settings.payday) {
                        ForEach(1...28, id: \.self) { Text("\($0)").tag($0) }
                    }
                    TextField(T("اسمك (لاكتشاف التحويل لنفسك)", "Your name (to spot self-transfers)"), text: $store.settings.myName)
                }
                .listRowBackground(Theme.card)

                Section(T("التنبيهات", "Notifications")) {
                    Toggle(isOn: $store.settings.morningEnabled) { row("sun.max.fill", Theme.warn, T("رسالة الصباح", "Morning budget"), T("ميزانيتك اليوم وأمس والفواتير", "Today's budget, yesterday, bills")) }
                    if store.settings.morningEnabled {
                        DatePicker(T("الوقت", "Time"), selection: timeBinding(hour: \.morningHour, minute: \.morningMinute), displayedComponents: .hourAndMinute)
                    }
                    Toggle(isOn: $store.settings.perTransactionAlerts) { row("bell.badge.fill", Theme.brand, T("مع كل عملية", "Every transaction"), T("المبلغ وكم باقي لك اليوم", "Amount and what's left today")) }
                    Toggle(isOn: $store.settings.budgetAlerts) { row("exclamationmark.triangle.fill", Theme.spend, T("تنبيهات الميزانية", "Budget alerts"), T("عند ٨٠٪ و١٠٠٪", "At 80% and 100%")) }
                    Toggle(isOn: $store.settings.eveningEnabled) { row("moon.stars.fill", Theme.commit, T("ملخص المساء", "Evening wrap-up"), T("وش صرفت اليوم", "What you spent today")) }
                    if store.settings.eveningEnabled {
                        DatePicker(T("الوقت", "Time"), selection: timeBinding(hour: \.eveningHour, minute: \.eveningMinute), displayedComponents: .hourAndMinute)
                    }
                    Toggle(isOn: $store.settings.weeklyEnabled) { row("calendar", Color(hex: "#6366F1"), T("ملخص الأسبوع", "Weekly recap"), T("كل سبت الساعة ٩ مساءً", "Saturdays at 9 pm")) }
                    Toggle(isOn: $store.settings.billReminders) { row("calendar.badge.clock", Theme.commit, T("تذكير الالتزامات", "Bill reminders"), T("قبل الموعد بيوم", "A day before")) }
                    Button(T("السماح بالإشعارات", "Allow notifications")) { Notifier.requestPermission { _ in Notifier.rescheduleAll(store) } }
                }
                .listRowBackground(Theme.card)

                Section(T("حساباتك وأقسامك", "Accounts & categories")) {
                    NavigationLink(value: SettingsRoute.accounts) { row("building.columns.fill", Color(hex: "#1D4ED8"), T("الحسابات والبطاقات", "Accounts & cards"), T("\(store.accounts.count) حساب", "\(store.accounts.count) accounts")) }
                    NavigationLink(value: SettingsRoute.categories) { row("square.grid.2x2.fill", Color(hex: "#F97316"), T("الأقسام", "Categories"), T("الأسماء والإخفاء", "Names and visibility")) }
                    NavigationLink(value: SettingsRoute.rules) { row("wand.and.stars", Theme.commit, T("قواعد التجار", "Merchant rules"), T("\(store.rules.count) قاعدة محفوظة", "\(store.rules.count) saved rules")) }
                    NavigationLink(value: SettingsRoute.widgets) { row("square.on.square.fill", Theme.brand, T("الودجت", "Widgets"), T("أضفها للشاشة الرئيسية والقفل", "Home and Lock Screen")) }
                }
                .listRowBackground(Theme.card)

                Section(T("الخصوصية والمظهر", "Privacy & look")) {
                    Toggle(isOn: $store.settings.faceID) { row("faceid", Theme.brand, T("قفل بـ Face ID", "Face ID lock"), nil) }
                    Toggle(isOn: $store.settings.hideAmounts) { row("eye.slash.fill", Theme.muted, T("إخفاء المبالغ", "Hide amounts"), nil) }
                    Picker(selection: $store.settings.language) {
                        Text("العربية").tag(AppLanguage.ar)
                        Text("English").tag(AppLanguage.en)
                    } label: { row("globe", Color(hex: "#0EA5E9"), T("اللغة", "Language"), nil) }
                    Picker(selection: $store.settings.appearance) {
                        Text(T("تلقائي", "Automatic")).tag(AppAppearance.system)
                        Text(T("فاتح", "Light")).tag(AppAppearance.light)
                        Text(T("داكن", "Dark")).tag(AppAppearance.dark)
                    } label: { row("circle.lefthalf.filled", Theme.muted, T("المظهر", "Appearance"), nil) }
                }
                .listRowBackground(Theme.card)

                Section {
                    NavigationLink(value: SettingsRoute.data) { row("externaldrive.fill", Theme.muted, T("النسخ الاحتياطي والبيانات", "Backup & data"), T("تصدير، استيراد، Excel", "Export, import, CSV")) }
                } footer: {
                    VStack(spacing: 4) {
                        Text(T("كل بياناتك محفوظة في جوالك فقط. راصد ما يرسل شي لأي سيرفر.", "All your data stays on your phone. Rased sends nothing to any server."))
                        Text("Rased \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"))")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                }
                .listRowBackground(Theme.card)
            }
            .screenBackground()
            .navigationTitle(T("الإعدادات", "Settings"))
            .navigationDestination(for: SettingsRoute.self) { route in
                switch route {
                case .guide: SMSGuideView()
                case .playground: PlaygroundView()
                case .inbox: InboxView()
                case .accounts: AccountsView()
                case .categories: CategoriesView()
                case .rules: RulesView()
                case .data: DataView()
                case .widgets: WidgetGalleryView()
                case .notifications: EmptyView()
                }
            }
            .onAppear {
                switch Screenshot.current {
                case "guide": path = [.guide]
                case "playground": path = [.playground]
                case "inbox": path = [.inbox]
                case "accounts": path = [.accounts]
                case "categories": path = [.categories]
                case "widgets": path = [.widgets]
                default: break
                }
            }
        }
    }

    func row(_ symbol: String, _ color: Color, _ title: String, _ subtitle: String?) -> some View {
        HStack(spacing: 12) {
            SymbolBadge(symbol: symbol, color: color, size: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if let subtitle { Text(subtitle).font(.caption).foregroundStyle(Theme.muted) }
            }
        }
    }

    func timeBinding(hour: WritableKeyPath<Settings, Int>, minute: WritableKeyPath<Settings, Int>) -> Binding<Date> {
        Binding(
            get: {
                Engine.calendar.date(bySettingHour: store.settings[keyPath: hour], minute: store.settings[keyPath: minute], second: 0, of: Date()) ?? Date()
            },
            set: { d in
                let c = Engine.calendar.dateComponents([.hour, .minute], from: d)
                store.settings[keyPath: hour] = c.hour ?? 8
                store.settings[keyPath: minute] = c.minute ?? 0
            })
    }
}

// MARK: - SMS automation guide

struct SMSGuideView: View {
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var testResult: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CardBox {
                    HStack(spacing: 12) {
                        SymbolBadge(symbol: "lock.shield.fill", color: Theme.brand, size: 44)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(T("ليش أتمتة؟", "Why an automation?")).font(.headline)
                            Text(T("الآيفون ما يسمح لأي تطبيق يقرأ رسائلك. الأتمتة ترسل لراصد رسائل البنك فقط (اللي فيها كلمة تختارها)، وتشتغل بالخلفية بدون ما تفتح التطبيق.",
                                   "iPhone doesn't let apps read your messages. The automation passes only bank messages (containing a word you choose) to Rased, in the background."))
                                .font(.subheadline).foregroundStyle(Theme.muted)
                        }
                    }
                }

                step(1, "square.stack.3d.up.fill", T("افتح تطبيق «الاختصارات» ← تبويب «الأتمتة» ← زر (+)", "Open Shortcuts → Automation tab → (+)"))
                step(2, "message.fill", T("اختر «رسالة» (Message)", "Choose “Message”"))
                step(3, "text.magnifyingglass", T("اضغط «الرسالة تحتوي» واكتب: SAR", "Tap “Message Contains” and type: SAR"),
                     note: T("بنكك يكتب «ريال» أو «ر.س» بدل SAR؟ سوّ أتمتة ثانية بنفس الخطوات بكلمة «ريال».",
                             "Bank writes “ريال” instead of SAR? Make a second automation with that word."))
                step(4, "bolt.fill", T("اختر «تشغيل فوراً» وأطفئ «الإشعار عند التشغيل»", "Choose “Run Immediately” and turn off “Notify When Run”"))
                step(5, "plus.square.fill", T("اضغط «أتمتة فارغة جديدة» ثم «إضافة إجراء»، وابحث عن «راصد» واختر «أضف رسالة بنك»",
                                               "Tap “New Blank Automation” → “Add Action”, search “Rased” → “أضف رسالة بنك”"))
                step(6, "arrow.turn.down.right", T("اضغط على كلمة «الرسالة» داخل الإجراء واختر «مدخل الاختصار» (Shortcut Input)",
                                                   "Tap “الرسالة” in the action and pick “Shortcut Input”"),
                     note: T("اختياري: وسّع الإجراء، وفي «المرسل» اختر مدخل الاختصار ← المرسل (Sender)، عشان يعرف اسم البنك.",
                             "Optional: expand the action and set “المرسل” to Shortcut Input → Sender so Rased knows the bank."))
                step(7, "checkmark.seal.fill", T("اضغط «تم». خلاص! أي رسالة بنك جديدة بتنضاف تلقائياً ويوصلك تنبيه بالمبلغ وكم باقي لك اليوم.",
                                                  "Tap Done. Every new bank SMS is now added automatically, with an alert showing what's left today."))

                Button {
                    if let url = URL(string: "shortcuts://") { openURL(url) }
                } label: {
                    Label(T("افتح الاختصارات", "Open Shortcuts"), systemImage: "arrow.up.forward.app.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .foregroundStyle(.white)
                }

                CardBox {
                    Label(T("إضافي: مدفوعات Apple Pay", "Extra: Apple Pay payments"), systemImage: "wallet.pass.fill").font(.headline)
                    Text(T("في «الأتمتة» اختر «المحفظة» (Wallet) ← اختر بطاقاتك ← إجراء «أضف دفعة Apple Pay» من راصد، والمبلغ = Shortcut Input ← المبلغ، والتاجر = Shortcut Input ← التاجر. لو وصلت رسالة البنك لنفس الدفعة، يدمجها راصد ولا يكررها.",
                           "In Automation choose “Wallet” → your cards → Rased's “Add Apple Pay payment” with Amount and Merchant from Shortcut Input. If the bank SMS also arrives, Rased merges them."))
                        .font(.subheadline).foregroundStyle(Theme.muted)
                }

                CardBox {
                    Label(T("جرّب الحين", "Try it now"), systemImage: "testtube.2").font(.headline)
                    Text(T("هذا الزر يضيف عملية تجريبية (١ ريال) عشان تتأكد إن التنبيهات والودجت شغالة، وتقدر تحذفها بعدين.",
                           "Adds a 1 SAR test transaction so you can check alerts and widgets; delete it afterwards."))
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    Button(T("أضف عملية تجريبية", "Add a test transaction")) {
                        let r = store.ingestSMS(text: "شراء PoS\nعبر:0000;مدى-ابل باي\nبـSAR 1\nلـRased Test\n", sender: nil, realtime: true)
                        testResult = r.status == .added ? T("✓ تمت الإضافة، شوف التنبيه.", "✓ Added, check the alert.") : r.summary
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.brand)
                    if let testResult { Text(testResult).font(.footnote.weight(.semibold)) }
                }
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle(T("ربط رسائل البنك", "Connect bank SMS"))
        .navigationBarTitleDisplayMode(.inline)
    }

    func step(_ n: Int, _ symbol: String, _ text: String, note: String? = nil) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(Theme.brand).frame(width: 32, height: 32)
                Text("\(n)").font(.headline.weight(.heavy)).foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: symbol).foregroundStyle(Theme.brand).frame(width: 20)
                    Text(text).font(.subheadline.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                }
                if let note {
                    Text(note).font(.caption).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
                        .padding(10)
                        .background(Theme.card2, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.stroke))
    }
}

// MARK: - Parser playground

struct PlaygroundView: View {
    @Environment(Store.self) private var store
    @State private var text = ""
    @State private var added: String?

    var body: some View {
        Form {
            Section {
                TextEditor(text: $text).frame(minHeight: 150).font(.footnote.monospaced())
                Button {
                    if let s = UIPasteboard.general.string { text = s }
                } label: { Label(T("لصق", "Paste"), systemImage: "doc.on.clipboard") }
            } header: { Text(T("رسالة البنك", "Bank SMS")) }
            .listRowBackground(Theme.card)

            if !text.trimmed.isEmpty {
                Section(T("وش فهم راصد", "What Rased read")) {
                    switch SMSParser.parse(text) {
                    case .ignored(let reason):
                        Label(ignoredText(reason), systemImage: "hand.raised.fill").foregroundStyle(Theme.warn)
                    case .unrecognized:
                        Label(T("ما قدرت أقرأها. لو هي عملية فعلاً، أرسل لي شكلها (بدون أرقامك) عشان أضيف صيغتها.",
                                "Couldn't read it. If it's a real transaction, share its layout (without your numbers) so it can be added."),
                              systemImage: "questionmark.circle.fill").foregroundStyle(Theme.spend)
                    case .transaction(let p):
                        let cat = store.category(Categorizer.category(kind: p.kind, counterparty: p.counterparty, text: text))
                        LabeledContent(T("النوع", "Type"), value: kindName(p.kind))
                        LabeledContent(T("المبلغ", "Amount"), value: Fmt.money(p.amount))
                        if let o = p.originalAmount, let c = p.originalCurrency { LabeledContent(T("الأصلي", "Original"), value: "\(Fmt.number(o)) \(c)") }
                        LabeledContent(T("التاجر / الشخص", "Merchant / person"), value: p.counterparty.map { Categorizer.displayName($0) } ?? "—")
                        LabeledContent(T("القسم", "Category"), value: Lang.isArabic ? cat.nameAR : cat.nameEN)
                        LabeledContent(T("البطاقة / الحساب", "Card / account"), value: p.last4.map { "••\($0)" } ?? "—")
                        LabeledContent(T("البنك", "Bank"), value: p.bank.map { Lang.isArabic ? Banks.info($0).nameAR : Banks.info($0).nameEN } ?? "—")
                        if let b = p.balance { LabeledContent(T("الرصيد", "Balance"), value: Fmt.money(b)) }
                        if let f = p.fee { LabeledContent(T("الرسوم", "Fee"), value: Fmt.money(f)) }
                        LabeledContent(T("التاريخ", "Date"), value: p.date.map { "\(Fmt.date($0, "dMMMy")) \(Fmt.time($0))" } ?? T("وقت الوصول", "Arrival time"))
                        Button(T("أضفها كعملية", "Add as transaction")) {
                            let r = store.ingestSMS(text: text, sender: nil, realtime: false, notify: false)
                            added = r.status == .added ? T("✓ أضيفت", "✓ Added") : (r.status == .duplicate ? T("موجودة من قبل", "Already there") : r.summary)
                        }
                        if let added { Text(added).font(.footnote.weight(.semibold)).foregroundStyle(Theme.income) }
                    }
                }
                .listRowBackground(Theme.card)
            }
        }
        .screenBackground()
        .navigationTitle(T("جرّب قراءة رسالة", "Test a message"))
        .onAppear {
            if Screenshot.current == "playground" {
                text = "شراء PoS\nعبر:4821;مدى-ابل باي\nبـSAR 23.50\nلـHALF MILLION\n20/12/26 08:41"
            }
        }
    }

    func ignoredText(_ r: IgnoreReason) -> String {
        switch r {
        case .otp: return T("رمز تحقق، يتم تجاهله", "Verification code: ignored")
        case .declined: return T("عملية مرفوضة، الفلوس ما طلعت", "Declined: no money moved")
        case .dueReminder: return T("تذكير بمبلغ مستحق، ليست عملية", "Due reminder, not a transaction")
        case .promo: return T("إعلان أو عرض", "Promotion")
        case .notTransaction, .noAmount: return T("ليست عملية مالية", "Not a transaction")
        }
    }
}

func kindName(_ k: TxKind) -> String {
    switch k {
    case .purchase: return T("شراء", "Purchase")
    case .onlinePurchase: return T("شراء أونلاين", "Online purchase")
    case .withdrawal: return T("سحب نقدي", "Cash withdrawal")
    case .transferOut: return T("تحويل صادر", "Transfer out")
    case .transferIn: return T("تحويل وارد", "Transfer in")
    case .salary: return T("راتب", "Salary")
    case .refund: return T("استرداد", "Refund")
    case .bill: return T("سداد فاتورة", "Bill payment")
    case .fee: return T("رسوم", "Fee")
    case .deposit: return T("إيداع", "Deposit")
    case .loanPayment: return T("قسط", "Installment")
    case .cardPayment: return T("سداد بطاقة", "Card payment")
    case .walletTopUp: return T("شحن محفظة (بين حساباتك)", "Wallet top-up (internal)")
    case .ownTransfer: return T("بين حساباتك", "Between your accounts")
    case .otherIn: return T("وارد", "Money in")
    case .otherOut: return T("صادر", "Money out")
    }
}

// MARK: - Inbox

struct InboxView: View {
    @Environment(Store.self) private var store
    @State private var adding: InboxItem?

    var body: some View {
        List {
            if store.inbox.isEmpty {
                EmptyState(symbol: "checkmark.circle", title: T("ما فيه شي للمراجعة", "Nothing to review"))
                    .listRowBackground(Theme.card)
            }
            ForEach(store.inbox) { item in
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.text).font(.footnote.monospaced()).lineLimit(8)
                    HStack {
                        Text(Fmt.dayTitle(item.date)).font(.caption).foregroundStyle(Theme.muted)
                        Spacer()
                        Button(T("أضف يدوياً", "Add manually")) { adding = item }
                            .buttonStyle(.borderedProminent).tint(Theme.brand).controlSize(.small)
                        Button(T("تجاهل", "Dismiss")) { store.dismissInbox(item.id) }
                            .buttonStyle(.bordered).controlSize(.small)
                    }
                }
                .padding(.vertical, 4)
                .listRowBackground(Theme.card)
            }
        }
        .screenBackground()
        .navigationTitle(T("رسائل للمراجعة", "Messages to review"))
        .toolbar {
            if !store.inbox.isEmpty {
                Button(T("مسح الكل", "Clear all")) {
                    store.inbox.removeAll()
                    store.changed(reschedule: false)
                }
            }
        }
        .sheet(item: $adding) { item in
            AddTransactionView()
                .onDisappear { store.dismissInbox(item.id) }
        }
    }
}
