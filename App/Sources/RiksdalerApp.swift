import SwiftUI
import OverviewFeature
import SalaryFeature
import BudgetFeature
import SkuldfriFeature
import SkuldfriCore
import EconomyKit

@main
struct RiksdalerApp: App {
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
    @ObservedObject private var householdStore = HouseholdStore.shared
    @ObservedObject private var store = StoreManager.shared
    @AppStorage("languageCode") private var languageCode = EconomyLocale.isSwedish ? "sv" : "en"

    init() {
        EconomyStore.shared.restoreTipPreferences()
        EconomyStore.shared.selectHousehold(id: householdStore.selectedHouseholdID)
        EconomyStore.shared.setLanguage(languageCode)
#if DEBUG
        // `-EkReset` wipes persisted data (household JSON files + all
        // UserDefaults) before seeding, so UI tests start from a clean
        // slate — otherwise links made by an earlier run persist and
        // disable the same loans in the next run.
        if CommandLine.arguments.contains("-EkReset") {
            HouseholdDataFiles.deleteAllData()
            if let bundleID = Bundle.main.bundleIdentifier {
                UserDefaults.standard.removePersistentDomain(forName: bundleID)
                // @AppStorage values may already be cached before init runs.
                // Reset them explicitly so -EkReset always shows the tour again.
                hasShownOnboarding = false
                referenceDataSharing = ReferenceDataSharing.undecided.rawValue
                EconomyStore.shared.resetTipPreferences()
            }
        }
        // `-EkSeed` fills the store with plausible values so simulator screenshots show
        // the fully integrated state (linked rows, % line, surplus banner) without data entry.
        if CommandLine.arguments.contains("-EkSeed"), !EconomyStore.shared.demoSeeded {
            EconomyStore.shared.update {
                // Derive the demo seed from Loan.demoLoans so Hem, Lån and
                // Budget all show the same loans. Fixed UUIDs keep Budget's
                // linked row valid after the Lån tab publishes the same
                // payments again. The first payment is linked by
                // BudgetView.addDemoRowsIfNeeded; the rest stay unlinked so
                // UI tests have free loans to link.
                let demoPayments = Loan.demoLoans.compactMap { Loan.loanPayment(for: $0) }
                let demoManualExpenses = 28_800
                let demoSavings = 3_500
                let demoLinkedLoanPayment = Int((demoPayments.first?.monthly ?? 0).rounded())
                let demoExpenses = -(demoManualExpenses + demoLinkedLoanPayment)
                let demoBudgetBalance = 43_000 + demoExpenses - demoSavings
                let demoCost = Cost(bills: Loan.demoLoans.flatMap(\.paybackSchedule),
                                    schedules: Loan.demoLoans.map(\.paybackSchedule))
                $0.loanPaymentMonthly = demoPayments.reduce(0) { $0 + $1.monthly }
                $0.loanPayments = demoPayments
                $0.loanAmortizationProfiles = Loan.demoLoans.compactMap(\.amortizationProfile)
                $0.remainingDebt = demoCost.remainingDebt()
                $0.budgetBalance = demoBudgetBalance
                // Match BudgetView.addDemoRowsIfNeeded: 43 000 kr income,
                // 28 800 kr manual expenses, plus the first linked loan.
                $0.budgetIncome = 43_000
                $0.budgetExpenses = demoExpenses
                $0.budgetExpensesExcludingLoans = -demoManualExpenses
                // Demo Sparande row (see BudgetView.addDemoRowsIfNeeded),
                // so the Hem savings card is populated without visiting
                // Budget first.
                $0.budgetSavings = demoSavings
                // Same schedule Skuldfri publishes, so the Hem future
                // simulation card is populated without visiting Lån first.
                $0.loanSchedule = Dictionary(uniqueKeysWithValues: Loan.simulationSchedule(for: Loan.demoLoans).map {
                    ($0.year, EconomyValues.LoanYear(
                        monthlyPayment: $0.monthlyInterest + $0.monthlyMortgage,
                        owed: Int($0.owed.rounded())))
                })
                let deductibleDemoCost = Cost(bills: Loan.demoLoans
                    .filter(\.deductible)
                    .flatMap(\.paybackSchedule))
                $0.interestRebateByYear = Dictionary(uniqueKeysWithValues: deductibleDemoCost.totalBills().map {
                    ($0.year, Int(($0.monthlyInterest * 12 * 0.3).rounded()))
                })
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
            // Members so the member picker in the Inkomst nav bar shows up
            // in screenshots/UI tests.
            if HouseholdStore.shared.household.members.isEmpty {
                // Fictional names keep App Store screenshots free of real people's data.
                _ = HouseholdStore.shared.addMember(named: "Alex")
                _ = HouseholdStore.shared.addMember(named: "Sam")
            }
        }
#endif
#if DEBUG
        // `-EkSkipOnboarding` pre-marks onboarding as seen (screenshots/UI tests).
        if CommandLine.arguments.contains("-EkSkipOnboarding") {
            hasShownOnboarding = true
            referenceDataSharing = ReferenceDataSharing.declined.rawValue
        }
        if CommandLine.arguments.contains("-EkAllowReferenceData") {
            ReferenceDataSharing.set(.allowed)
            referenceDataSharing = ReferenceDataSharing.allowed.rawValue
        }
#endif
        Task { @MainActor in
            AppIconSwitcher.shared.applySavedStyle(isPro: StoreManager.shared.isPro)
        }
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
    @State private var showFirstLoanEditor = false
    /// First-launch guided tour (over the Hem tab). Settings can show it again.
    @AppStorage("hasShownOnboarding") private var hasShownOnboarding = false
    @AppStorage(ReferenceDataSharing.storageKey) private var referenceDataSharing = ReferenceDataSharing.undecided.rawValue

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
            SkuldfriView(addFirstLoanRequest: $showFirstLoanEditor)
                .tabItem { Label(EconomyLocale.isSwedish ? "Lån" : "Loans", systemImage: "checkmark.seal") }
                .tag(3)
            NavigationStack { SettingsView() }
                .tabItem { Label(EconomyLocale.isSwedish ? "Inställningar" : "Settings", systemImage: "gearshape") }
                .tag(4)
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .fullScreenCover(isPresented: Binding(
            get: { !hasShownOnboarding || referenceDataSharing == ReferenceDataSharing.undecided.rawValue },
            set: { if !$0 { hasShownOnboarding = true } }
        )) { GuidedTour(onAddFirstLoan: { showFirstLoanEditor = true }) }
        .onAppear {
            EconomyStore.shared.selectHousehold(id: householdStore.selectedHouseholdID)
            // Hem reads budget totals from the shared store; publish them
            // now instead of waiting for the Budget tab to load.
            #if DEBUG
            if !EconomyStore.shared.demoSeeded {
                publishLoanTotals(householdID: householdStore.selectedHouseholdID)
                BudgetTotals.publish(householdID: householdStore.selectedHouseholdID)
            }
            #else
            publishLoanTotals(householdID: householdStore.selectedHouseholdID)
            BudgetTotals.publish(householdID: householdStore.selectedHouseholdID)
            #endif
            // Pension accrual feeds the Hem savings card; it depends
            // only on persisted settings, so it is safe in demo mode too.
            publishPensionAccrual(settings: CalcSettings.shared, year: CalcSettings.shared.år)
        }
        .onChange(of: economy.tabRequest) { _, tab in
            // A feature (e.g. the surplus banner) asked to switch tabs.
            guard let tab else { return }
            selection = tab.rawValue
            _ = EconomyStore.shared.consumeTabRequest()
        }
        .onChange(of: store.isPro) { _, isPro in
            AppIconSwitcher.shared.applySavedStyle(isPro: isPro)
            if !isPro {
                // Trial expiry/revocation freezes the selected household's
                // linked rows without deleting their current values.
                BudgetTotals.publish(householdID: householdStore.selectedHouseholdID)
            }
        }
        .onChange(of: householdStore.selectedHouseholdID) { _, householdID in
            // Switch household-owned values before publishing any totals.
            EconomyStore.shared.selectHousehold(id: householdID)
            publishLoanTotals(householdID: householdID)
            BudgetTotals.publish(householdID: householdID)
            publishPensionAccrual(settings: CalcSettings.shared, year: CalcSettings.shared.år)
        }
        // Loan edits can change linked budget rows even when Budget was not
        // opened. Republish from disk so Hem and Budget stay consistent.
        .onChange(of: economy.values.loanPayments) { _, _ in
            guard !EconomyStore.shared.demoSeeded else { return }
            BudgetTotals.publish(householdID: householdStore.selectedHouseholdID)
        }
    }
}
