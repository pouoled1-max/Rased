import AppIntents
import Foundation

// Actions for the Shortcuts app. The Messages automation calls "Add bank SMS" with the message text.

struct AddBankSMSIntent: AppIntent {
    static var title: LocalizedStringResource = "أضف رسالة بنك"
    static var description = IntentDescription("يقرأ رسالة البنك ويسجل العملية في راصد. Reads a bank SMS and records it in Rased.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "الرسالة", description: "نص رسالة البنك (مدخل الاختصار)")
    var message: String

    @Parameter(title: "المرسل", description: "اختياري: اسم البنك المرسل")
    var sender: String?

    static var parameterSummary: some ParameterSummary {
        Summary("أضف رسالة البنك \(\.$message) إلى راصد") {
            \.$sender
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let store = Store.shared
        let result = store.ingestSMS(text: message, sender: sender, receivedAt: Date(), realtime: true)
        return .result(value: result.summary)
    }
}

struct AddWalletPaymentIntent: AppIntent {
    static var title: LocalizedStringResource = "أضف دفعة Apple Pay"
    static var description = IntentDescription("لأتمتة «المحفظة»: يسجل المبلغ واسم التاجر. For the Wallet automation.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "المبلغ")
    var amount: Double

    @Parameter(title: "التاجر")
    var merchant: String

    @Parameter(title: "البطاقة")
    var card: String?

    static var parameterSummary: some ParameterSummary {
        Summary("سجّل \(\.$amount) لدى \(\.$merchant)") {
            \.$card
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        guard amount > 0 else { return .result(value: "ignored") }
        let result = Store.shared.addFromWallet(amount: amount, merchant: merchant, card: card)
        return .result(value: result.summary)
    }
}

struct TodayBudgetIntent: AppIntent {
    static var title: LocalizedStringResource = "كم باقي لي اليوم؟"
    static var description = IntentDescription("ميزانية اليوم وباقي الدورة. Today's budget.")
    static var openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<Double> {
        let info = Store.shared.cycleInfo()
        let text = T("باقي لك اليوم \(Fmt.money(info.leftToday)) من \(Fmt.money(info.allowanceToday)). باقي الدورة \(Fmt.money(info.remaining)) والراتب بعد \(Fmt.days(info.daysToPayday)).",
                     "You have \(Fmt.money(info.leftToday)) left today out of \(Fmt.money(info.allowanceToday)). \(Fmt.money(info.remaining)) left this cycle, payday in \(info.daysToPayday) days.")
        return .result(value: info.leftToday, dialog: "\(text)")
    }
}

struct RasedShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: TodayBudgetIntent(),
                    phrases: ["كم باقي لي اليوم في \(.applicationName)",
                              "ميزانيتي اليوم في \(.applicationName)",
                              "How much can I spend today in \(.applicationName)"],
                    shortTitle: "ميزانية اليوم",
                    systemImageName: "gauge.with.dots.needle.50percent")
    }
}
