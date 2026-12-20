import Foundation
import UserNotifications

/// Local notifications: morning budget, per-transaction alerts, evening and weekly summaries, bill reminders.
/// Everything is recalculated after each new transaction, so scheduled messages always use the latest numbers.
enum Notifier {
    static var center: UNUserNotificationCenter { UNUserNotificationCenter.current() }

    static func requestPermission(_ done: ((Bool) -> Void)? = nil) {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async { done?(granted) }
        }
    }

    // MARK: Immediate

    static func post(id: String, title: String, body: String, thread: String = "rased.tx") {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.threadIdentifier = thread
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    static func unreadable() {
        post(id: "rased.inbox.\(UUID().uuidString)",
             title: T("رسالة بنك ما قدرت أقراها", "A bank SMS I couldn't read"),
             body: T("افتح راصد ← الإعدادات ← رسائل للمراجعة، وأضفها بضغطة.", "Open Rased → Settings → Messages to review, and add it in one tap."),
             thread: "rased.inbox")
    }

    static func transactionAlert(_ tx: Transaction, before: CycleInfo, after: CycleInfo, store: Store) {
        let s = store.settings
        let cat = store.category(tx.categoryID)
        let catName = Lang.isArabic ? cat.nameAR : cat.nameEN

        if s.perTransactionAlerts {
            switch tx.flow {
            case .expense:
                var body: String
                if tx.commitmentID != nil {
                    body = T("انخصم من التزاماتك، ما يأثر على ميزانية اليوم.", "Paid from your commitments; today's budget is unchanged.")
                } else if after.leftToday >= 0 {
                    body = T("باقي لك اليوم \(Fmt.money(after.leftToday)) · باقي الدورة \(Fmt.money(after.remaining))",
                             "Left today \(Fmt.money(after.leftToday)) · Left this cycle \(Fmt.money(after.remaining))")
                } else {
                    body = T("تجاوزت حد اليوم بـ \(Fmt.money(-after.leftToday)) · باقي الدورة \(Fmt.money(after.remaining))",
                             "Over today's limit by \(Fmt.money(-after.leftToday)) · Left this cycle \(Fmt.money(after.remaining))")
                }
                if let bal = tx.balanceAfter { body += T(" · رصيدك \(Fmt.money(bal))", " · Balance \(Fmt.money(bal))") }
                post(id: "rased.tx.\(tx.id)", title: "−\(Fmt.money(tx.amount)) · \(tx.title) · \(catName)", body: body)
            case .income:
                let emoji = tx.categoryID == Cat.salary ? " 🎉" : ""
                post(id: "rased.tx.\(tx.id)", title: "+\(Fmt.money(tx.amount)) · \(tx.title)\(emoji)",
                     body: tx.categoryID == Cat.salary
                        ? T("وصل الراتب. ميزانية اليوم \(Fmt.money(after.allowanceToday)).", "Salary is in. Today's budget is \(Fmt.money(after.allowanceToday)).")
                        : T("دخل هذه الدورة: \(Fmt.money(after.income))", "Income this cycle: \(Fmt.money(after.income))"))
            case .refund:
                post(id: "rased.tx.\(tx.id)", title: "+\(Fmt.money(tx.amount)) · \(tx.title)",
                     body: T("رجع لميزانيتك. باقي الدورة \(Fmt.money(after.remaining))", "Back in your budget. Left this cycle \(Fmt.money(after.remaining))"))
            case .internalTransfer:
                break
            }
        }

        guard s.budgetAlerts, tx.flow == .expense, !tx.excluded else { return }
        let cycleKey = "\(Int(after.start.timeIntervalSince1970))"
        // Whole-cycle budget.
        if before.spent < after.budget && after.spent >= after.budget && after.budget > 0 {
            alertOnce(store, key: "budget100.\(cycleKey)", title: T("خلصت ميزانية الدورة", "Cycle budget used up"),
                      body: T("صرفت \(Fmt.money(after.spent)) من \(Fmt.money(after.budget)). باقي للراتب \(Fmt.days(after.daysToPayday)).",
                              "You spent \(Fmt.money(after.spent)) of \(Fmt.money(after.budget)). \(after.daysToPayday) days to payday."))
        } else if before.spent < after.budget * 0.8 && after.spent >= after.budget * 0.8 && after.budget > 0 {
            alertOnce(store, key: "budget80.\(cycleKey)", title: T("وصلت ٨٠٪ من ميزانية الدورة", "80% of your cycle budget used"),
                      body: T("باقي \(Fmt.money(after.remaining)) لـ \(Fmt.days(after.daysLeft)).", "\(Fmt.money(after.remaining)) left for \(after.daysLeft) days."))
        }
        // Category budget.
        if let limit = cat.budget, limit > 0 {
            let spentNow = store.spent(in: cat.id, from: after.start, to: after.end)
            let spentBefore = spentNow - tx.spendValue
            if spentBefore < limit && spentNow >= limit {
                alertOnce(store, key: "cat100.\(cat.id).\(cycleKey)", title: T("تجاوزت ميزانية \(catName)", "\(catName) budget exceeded"),
                          body: T("صرفت \(Fmt.money(spentNow)) من \(Fmt.money(limit)) هذه الدورة.", "\(Fmt.money(spentNow)) of \(Fmt.money(limit)) this cycle."))
            } else if spentBefore < limit * 0.8 && spentNow >= limit * 0.8 {
                alertOnce(store, key: "cat80.\(cat.id).\(cycleKey)", title: T("قربت تخلص ميزانية \(catName)", "\(catName) budget almost used"),
                          body: T("باقي \(Fmt.money(limit - spentNow)) من \(Fmt.money(limit)).", "\(Fmt.money(limit - spentNow)) left of \(Fmt.money(limit))."))
            }
        }
    }

    static func alertOnce(_ store: Store, key: String, title: String, body: String) {
        guard !store.alertsSent.contains(key) else { return }
        store.alertsSent.append(key)
        if store.alertsSent.count > 200 { store.alertsSent.removeFirst(store.alertsSent.count - 200) }
        post(id: "rased.alert.\(key)", title: title, body: body, thread: "rased.alerts")
    }

    // MARK: Scheduled

    static func rescheduleAll(_ store: Store) {
        let s = store.settings
        center.removeAllPendingNotificationRequests()
        let cal = Engine.calendar
        let now = Date()

        func at(_ day: Date, _ hour: Int, _ minute: Int) -> Date {
            cal.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }
        func schedule(_ id: String, _ date: Date, _ title: String, _ body: String, thread: String) {
            guard date > now else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            content.threadIdentifier = thread
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            center.add(UNNotificationRequest(identifier: id, content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
        }

        // Morning briefing for the next 7 days.
        if s.morningEnabled {
            var first = at(now, s.morningHour, s.morningMinute)
            if first <= now { first = cal.date(byAdding: .day, value: 1, to: first) ?? first }
            for k in 0..<7 {
                guard let when = cal.date(byAdding: .day, value: k, to: first) else { continue }
                let info = store.cycleInfo(now: when)
                let morning = morningText(store: store, info: info, when: when, knowsYesterday: k == 0)
                schedule("rased.morning.\(k)", when, morning.title, morning.body, thread: "rased.daily")
            }
        }

        // Evening wrap-up.
        if s.eveningEnabled {
            var when = at(now, s.eveningHour, s.eveningMinute)
            var info = store.cycleInfo(now: now)
            if when <= now {
                when = cal.date(byAdding: .day, value: 1, to: when) ?? when
                info = store.cycleInfo(now: when)
            }
            let title: String
            let body: String
            if info.spentToday <= 0.004 {
                title = T("يوم بدون صرف 👏", "A no-spend day 👏")
                body = T("وفّرت \(Fmt.money(info.allowanceToday)) اليوم، وتنضاف لميزانية باقي الأيام.",
                         "You saved \(Fmt.money(info.allowanceToday)) today; it rolls into the coming days.")
            } else if info.leftToday >= 0 {
                title = T("ملخص اليوم: صرفت \(Fmt.money(info.spentToday))", "Today: you spent \(Fmt.money(info.spentToday))")
                body = T("ضمن حدك (\(Fmt.money(info.allowanceToday))) ووفّرت \(Fmt.money(info.leftToday)). باقي الدورة \(Fmt.money(info.remaining)).",
                         "Within your limit (\(Fmt.money(info.allowanceToday))), \(Fmt.money(info.leftToday)) saved. \(Fmt.money(info.remaining)) left this cycle.")
            } else {
                title = T("ملخص اليوم: صرفت \(Fmt.money(info.spentToday))", "Today: you spent \(Fmt.money(info.spentToday))")
                body = T("أعلى من حدك بـ \(Fmt.money(-info.leftToday)). ميزانية بكرة \(Fmt.money(info.allowanceTomorrow)).",
                         "\(Fmt.money(-info.leftToday)) over your limit. Tomorrow's budget: \(Fmt.money(info.allowanceTomorrow)).")
            }
            schedule("rased.evening", when, title, body, thread: "rased.daily")
        }

        // Weekly recap: Saturday night (the Saudi week runs Sunday → Saturday).
        if s.weeklyEnabled {
            var comps = DateComponents()
            comps.weekday = 7
            comps.hour = 21
            comps.minute = 0
            if let when = cal.nextDate(after: now, matching: comps, matchingPolicy: .nextTime) {
                let weekStart = cal.date(byAdding: .day, value: -6, to: cal.startOfDay(for: when))!
                let weekEnd = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: when))!
                let prevStart = cal.date(byAdding: .day, value: -7, to: weekStart)!
                let thisWeek = Engine.spending(store.transactions, from: weekStart, to: weekEnd).reduce(0) { $0 + $1.spendValue }
                let lastWeek = Engine.spending(store.transactions, from: prevStart, to: weekStart).reduce(0) { $0 + $1.spendValue }
                let top = Engine.byCategory(store.transactions, from: weekStart, to: weekEnd).first
                var body = ""
                if lastWeek > 0 {
                    let change = (thisWeek - lastWeek) / lastWeek
                    body = change >= 0
                        ? T("أعلى من الأسبوع الماضي بـ \(Fmt.percent(change)).", "\(Fmt.percent(change)) more than last week.")
                        : T("أقل من الأسبوع الماضي بـ \(Fmt.percent(-change)) 👏", "\(Fmt.percent(-change)) less than last week 👏")
                }
                if let top {
                    let c = store.category(top.key)
                    body += T(" أكثر قسم: \(c.nameAR) (\(Fmt.money(top.total))).", " Top category: \(c.nameEN) (\(Fmt.money(top.total))).")
                }
                schedule("rased.weekly", when, T("أسبوعك: صرفت \(Fmt.money(thisWeek))", "Your week: \(Fmt.money(thisWeek)) spent"),
                         body.trimmed.isEmpty ? T("افتح راصد وشوف وين راحت فلوسك.", "Open Rased to see where it went.") : body.trimmed,
                         thread: "rased.weekly")
            }
        }

        // Bill reminders: the day before at 9:00, and the morning of.
        if s.billReminders {
            let items = Engine.dueItems(commitments: store.commitments.filter(\.remind),
                                        from: now, to: cal.date(byAdding: .day, value: 40, to: now)!)
            for (i, item) in items.prefix(24).enumerated() {
                let dayBefore = at(cal.date(byAdding: .day, value: -1, to: item.date)!, 9, 0)
                schedule("rased.bill.\(i).before", dayBefore,
                         T("بكرة موعد \(item.commitment.name)", "\(item.commitment.name) is due tomorrow"),
                         T("المبلغ \(Fmt.money(item.amount)). تأكد إن رصيدك يكفي.", "Amount \(Fmt.money(item.amount)). Make sure the balance covers it."),
                         thread: "rased.bills")
            }
        }
    }

    static func morningText(store: Store, info: CycleInfo, when: Date, knowsYesterday: Bool) -> (title: String, body: String) {
        let cal = Engine.calendar
        var parts: [String] = []
        let isNewCycle = info.dayIndex == 1
        if knowsYesterday && !isNewCycle {
            let today = cal.startOfDay(for: when)
            let yesterday = cal.date(byAdding: .day, value: -1, to: today)!
            let spentYesterday = Engine.spending(store.transactions, from: yesterday, to: today, includeCommitments: false)
                .reduce(0) { $0 + $1.spendValue }
            parts.append(spentYesterday <= 0.004
                         ? T("أمس ما صرفت شي 👏", "No spending yesterday 👏")
                         : T("أمس صرفت \(Fmt.money(spentYesterday))", "Yesterday: \(Fmt.money(spentYesterday))"))
        }
        parts.append(T("باقي الدورة \(Fmt.money(info.remaining))", "\(Fmt.money(info.remaining)) left this cycle"))
        if info.daysToPayday > 0 {
            parts.append(T("الراتب بعد \(Fmt.days(info.daysToPayday))", "payday in \(info.daysToPayday) days"))
        }
        let soon = info.due.filter { Engine.days(from: when, to: $0.date) <= 2 && Engine.days(from: when, to: $0.date) >= 0 }
        if let bill = soon.first {
            let d = Engine.days(from: when, to: bill.date)
            parts.append(T("\(bill.commitment.name) \(Fmt.inDays(d)) (\(Fmt.money(bill.amount)))",
                           "\(bill.commitment.name) due \(Fmt.inDays(d)) (\(Fmt.money(bill.amount)))"))
        }
        let title = isNewCycle
            ? T("☀️ بداية دورة جديدة: ميزانيتك اليوم \(Fmt.money(info.allowanceToday))", "☀️ New cycle: today's budget \(Fmt.money(info.allowanceToday))")
            : T("☀️ ميزانيتك اليوم \(Fmt.money(info.allowanceToday))", "☀️ Today's budget: \(Fmt.money(info.allowanceToday))")
        return (title, parts.joined(separator: " · "))
    }
}

/// Shows banners while the app is open too.
final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationPresenter()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }
}
