import SwiftUI
import Observation
import UserNotifications
import LocalAuthentication

@main
struct RasedApp: App {
    @State private var store: Store
    @State private var app = AppState()
    @Environment(\.scenePhase) private var phase

    init() {
        let store = Store.shared
        if let screen = Screenshot.current {
            DemoData.load(into: store, screen: screen)
        }
        _store = State(initialValue: store)
        UNUserNotificationCenter.current().delegate = NotificationPresenter.shared
        if store.settings.faceID && Screenshot.current == nil {
            _app = State(initialValue: AppState(locked: true))
        }
    }

    var body: some Scene {
        WindowGroup {
            let _ = (Lang.current = store.settings.language)
            RootView()
                .environment(store)
                .environment(app)
                .environment(\.layoutDirection, store.settings.language == .ar ? .rightToLeft : .leftToRight)
                .environment(\.locale, Lang.locale)
                .preferredColorScheme(colorScheme)
                .id(store.settings.language)
                .onChange(of: store.settings) { _, _ in
                    store.changed()
                }
                .onChange(of: phase) { _, newPhase in
                    switch newPhase {
                    case .active:
                        app.now = Date()
                        if !store.demoMode {
                            Notifier.rescheduleAll(store)
                            WidgetBridge.update(store)
                        }
                    case .background:
                        store.saveNow()
                        if store.settings.faceID { app.locked = true }
                    default:
                        break
                    }
                }
        }
    }

    var colorScheme: ColorScheme? {
        if let forced = Screenshot.colorScheme { return forced }
        switch store.settings.appearance {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

// MARK: - App state

@Observable
final class AppState {
    enum Tab: Hashable { case home, activity, plan, insights, settings }

    var tab: Tab = .home
    var showAdd = false
    var addIncome = false
    var locked = false
    var now = Date()
    var activityCategory: String?
    var activityPeriod: ActivityPeriod = .cycle

    init(locked: Bool = false) {
        self.locked = locked
        if let s = Screenshot.current {
            switch s {
            case "activity", "calendar", "detail": tab = .activity
            case "plan", "commitments", "goals", "debts", "afford", "budgets": tab = .plan
            case "insights", "insights2": tab = .insights
            case "settings", "guide", "playground", "inbox", "accounts", "categories", "widgets": tab = .settings
            case "add": showAdd = true
            default: tab = .home
            }
        }
    }

    func unlock() {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            locked = false
            return
        }
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: T("افتح راصد", "Unlock Rased")) { ok, _ in
            DispatchQueue.main.async { if ok { self.locked = false } }
        }
    }
}

enum ActivityPeriod: String, CaseIterable, Identifiable {
    case cycle, lastCycle, month, all
    var id: String { rawValue }
    var title: String {
        switch self {
        case .cycle: return T("هذه الدورة", "This cycle")
        case .lastCycle: return T("الدورة الماضية", "Last cycle")
        case .month: return T("آخر ٣٠ يوم", "Last 30 days")
        case .all: return T("الكل", "All")
        }
    }
}

// MARK: - Screenshot mode (CI design review)

enum Screenshot {
    static let current: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-screenshot"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }()

    static let colorScheme: ColorScheme? = {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-dark") { return .dark }
        if args.contains("-light") { return .light }
        return nil
    }()

    static var english: Bool { ProcessInfo.processInfo.arguments.contains("-english") }
}

// MARK: - Root

struct RootView: View {
    @Environment(Store.self) private var store
    @Environment(AppState.self) private var app

    var body: some View {
        @Bindable var app = app
        TabView(selection: $app.tab) {
            HomeView()
                .tag(AppState.Tab.home)
                .tabItem { Label(T("الرئيسية", "Home"), systemImage: "house.fill") }
            ActivityView()
                .tag(AppState.Tab.activity)
                .tabItem { Label(T("العمليات", "Activity"), systemImage: "list.bullet.rectangle.portrait.fill") }
            PlanView()
                .tag(AppState.Tab.plan)
                .tabItem { Label(T("التخطيط", "Plan"), systemImage: "target") }
            InsightsView()
                .tag(AppState.Tab.insights)
                .tabItem { Label(T("التحليل", "Insights"), systemImage: "chart.pie.fill") }
            SettingsView()
                .tag(AppState.Tab.settings)
                .tabItem { Label(T("الإعدادات", "Settings"), systemImage: "gearshape.fill") }
        }
        .tint(Theme.brand)
        .sheet(isPresented: $app.showAdd) {
            AddTransactionView(startIncome: app.addIncome)
        }
        .fullScreenCover(isPresented: Binding(
            get: { (!store.settings.onboarded && Screenshot.current == nil) || Screenshot.current == "onboarding" },
            set: { _ in })) {
            OnboardingView()
        }
        .overlay {
            if app.locked { LockView() }
        }
    }
}

struct LockView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        ZStack {
            LinearGradient(colors: Theme.heroColors, startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "lock.fill").font(.system(size: 40, weight: .bold))
                Text(T("راصد مقفل", "Rased is locked")).font(.title2.bold())
                Button {
                    app.unlock()
                } label: {
                    Label(T("افتح بـ Face ID", "Unlock with Face ID"), systemImage: "faceid")
                        .font(.headline)
                        .padding(.horizontal, 22).padding(.vertical, 12)
                        .background(.white.opacity(0.18), in: Capsule())
                }
            }
            .foregroundStyle(.white)
        }
        .onAppear { app.unlock() }
    }
}
