import SwiftUI
import OverviewFeature
import SalaryFeature
import BudgetFeature
import SkuldfriFeature
import EconomyKit

@main
struct EkonomiApp: App {
    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
    }
}

/// The consolidated household-economy app: Hem (household overview),
/// Lön (salary/parental-benefit calculator), Budget, Skuldfri (debt payoff),
/// plus a Settings tab.
struct RootTabView: View {
    /// Shared economy state; also receives cross-tab requests from the surplus banners.
    @StateObject private var economy = EconomyStoreModel()

    init() {
#if DEBUG
        // `-EkSeed` fills the store with plausible values so simulator screenshots show
        // the fully integrated state (linked rows, % line, surplus banner) without data entry.
        if CommandLine.arguments.contains("-EkSeed"), !EconomyStore.shared.demoSeeded {
            EconomyStore.shared.update {
                $0.loanPaymentMonthly = 14_500
                // The add menu and linked budget rows read `loanPayments`, not
                // the legacy scalar above — seed one payment or "Lånebelopp"
                // stays disabled (and UI tests probing it fail).
                // BudgetView.addDemoRowsIfNeeded links the FIRST payment as a
                // demo row, so seed extra payments that stay unlinked — the
                // loan picker disables already-linked loans and UI tests need
                // free ones to link.
                $0.loanPayments = [
                    EconomyValues.LoanPayment(
                        id: UUID(), title: "Bostadslån", monthly: 14_500,
                        monthlyInterest: 2_400, monthlyMortgage: 12_100),
                    EconomyValues.LoanPayment(
                        id: UUID(), title: "Billån", monthly: 3_800,
                        monthlyInterest: 310, monthlyMortgage: 3_490),
                    EconomyValues.LoanPayment(
                        id: UUID(), title: "Kontokredit", monthly: 900,
                        monthlyInterest: 720, monthlyMortgage: 180)
                ]
                $0.remainingDebt = 950_000
                $0.budgetBalance = 31_700
            }
            EconomyStore.shared.markDemoSeeded()
            // The Lön slider reads the gross salary from CalcSettings (persisted as
            // UserDefaults "salary"); seed it directly so the ruler shows a realistic
            // position in screenshots. didSet persists it for later launches.
            if CalcSettings.shared.salary == 0 {
                CalcSettings.shared.salary = 32_000
            }
            // A kommun makes the tax-table lookup run, so "Efter skatt" and the
            // F-kassa payout show real numbers in screenshots.
            if CalcSettings.shared.kommun.isEmpty, let first = CalcSettings.kommunlista().first {
                CalcSettings.shared.kommun = first
            }
        }
#endif
#if DEBUG
        // `-EkSkipOnboarding` pre-marks onboarding as seen (screenshots/UI tests).
        if CommandLine.arguments.contains("-EkSkipOnboarding") {
            UserDefaults.standard.set(true, forKey: "hasShownOnboarding")
        }
#endif
    }
    /// Launch argument `-EkTab N` preselects a tab (0=Hem, 1=Inkomst, 2=Budget, 3=Lån, 4=Inställningar).
    /// Used for screenshots/UI tests; harmless in normal use.
#if DEBUG
    @State private var selection: Int = {
        if let i = CommandLine.arguments.firstIndex(of: "-EkTab"),
           i + 1 < CommandLine.arguments.count,
           let n = Int(CommandLine.arguments[i + 1]), (0...4).contains(n) {
            return n
        }
        return 0
    }()
#else
    @State private var selection: Int = 0
#endif
    /// `-EkShowPaywall` presents the Pro paywall on launch (screenshots/UI tests).
#if DEBUG
    @State private var showPaywall = CommandLine.arguments.contains("-EkShowPaywall")
#else
    @State private var showPaywall = false
#endif
    /// First-launch guided tour (over the Hem tab). Settings can show it again.
    @AppStorage("hasShownOnboarding") private var hasShownOnboarding = false

    var body: some View {
        TabView(selection: $selection) {
            OverviewView()
                .tabItem { Label(EconomyLocale.isSwedish ? "Hem" : "Home", systemImage: "house") }
                .tag(0)
            IncomeView()
                .tabItem { Label(EconomyLocale.isSwedish ? "Inkomst" : "Income", systemImage: "banknote") }
                .tag(1)
            BudgetView()
                .tabItem { Label(EconomyLocale.isSwedish ? "Budget" : "Budget", systemImage: "chart.pie") }
                .tag(2)
            SkuldfriView()
                .tabItem { Label(EconomyLocale.isSwedish ? "Lån" : "Loans", systemImage: "checkmark.seal") }
                .tag(3)
            NavigationStack { SettingsView() }
                .tabItem { Label(EconomyLocale.isSwedish ? "Inställningar" : "Settings", systemImage: "gearshape") }
                .tag(4)
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .fullScreenCover(isPresented: Binding(
            get: { !hasShownOnboarding },
            set: { if !$0 { hasShownOnboarding = true } }
        )) { GuidedTour() }
        .onChange(of: economy.tabRequest) { _, tab in
            // A feature (e.g. the surplus banner) asked to switch tabs.
            guard let tab else { return }
            selection = tab.rawValue
            _ = EconomyStore.shared.consumeTabRequest()
        }
    }
}
