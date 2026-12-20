import Foundation
import WidgetKit

enum WidgetBridge {
    static func snapshot(_ store: Store) -> WidgetSnapshot {
        let info = store.cycleInfo()
        let next = info.due.first ?? Engine.dueItems(commitments: store.commitments, from: Date(),
                                                     to: Date().addingTimeInterval(86400 * 40)).first
        let recent = store.transactions.filter { $0.flow != .internalTransfer }.prefix(3).map { t -> WidgetTx in
            let c = store.category(t.categoryID)
            return WidgetTx(title: t.title, amount: t.amount, income: t.flow == .income || t.flow == .refund, date: t.date,
                            symbol: c.symbol, colorHex: c.colorHex)
        }
        return WidgetSnapshot(
            generatedAt: Date(), arabic: Lang.isArabic, currency: Fmt.currency, hideAmounts: store.settings.hideAmounts,
            allowanceToday: info.allowanceToday, spentToday: info.spentToday, leftToday: info.leftToday,
            allowanceTomorrow: info.allowanceTomorrow, budget: info.budget, spent: info.spent, remaining: info.remaining,
            daysLeft: info.daysLeft, dayIndex: info.dayIndex, daysTotal: info.daysTotal, daysToPayday: info.daysToPayday,
            nextBillName: next?.commitment.name, nextBillAmount: next?.amount, nextBillDate: next?.date,
            recent: Array(recent))
    }

    static func update(_ store: Store) {
        guard !store.demoMode else { return }
        SharedFile.write(snapshot(store))
        WidgetCenter.shared.reloadAllTimelines()
    }
}
