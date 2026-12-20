import SwiftUI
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

/// Three modules of the consolidated household-economy app:
/// Lön (salary/parental-benefit calculator), Budget, Skuldfri (debt payoff).
struct RootTabView: View {
    /// Shared economy state; also receives cross-tab requests from the surplus banners.
    @StateObject private var economy = EconomyStoreModel()
    @ObservedObject private var settingsRequester = SettingsRequester.shared

    init() {
        // `-EkSeed` fills the store with plausible values so simulator screenshots show
        // the fully integrated state (linked rows, % line, surplus banner) without data entry.
        if CommandLine.arguments.contains("-EkSeed"), !EconomyStore.shared.demoSeeded {
            EconomyStore.shared.update {
                $0.netSalaryMonthly = 32_000
                $0.loanPaymentMonthly = 14_500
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
        // `-EkSkipOnboarding` pre-marks onboarding as seen (screenshots/UI tests).
        if CommandLine.arguments.contains("-EkSkipOnboarding") {
            UserDefaults.standard.set(true, forKey: "hasShownOnboarding")
        }
        // `-EkSettings` opens the Settings sheet shortly after launch
        // (screenshots/UI tests); harmless in normal use.
        if CommandLine.arguments.contains("-EkSettings") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                SettingsRequester.shared.request()
            }
        }
    }

    /// Launch argument `-EkTab N` preselects a tab (0=Lön, 1=F-kassa, 2=Budget, 3=Skuldfri).
    /// Used for screenshots/UI tests; harmless in normal use.
    @State private var selection: Int = {
        if let i = CommandLine.arguments.firstIndex(of: "-EkTab"),
           i + 1 < CommandLine.arguments.count,
           let n = Int(CommandLine.arguments[i + 1]), (0...3).contains(n) {
            return n
        }
        return 0
    }()

    var body: some View {
        TabView(selection: $selection) {
            SalaryView()
                .tabItem { Label("Lön", systemImage: "banknote") }
                .tag(0)
            FkassaView(settings: CalcSettings.shared)
                .tabItem { Label("F-kassa", systemImage: "stroller") }
                .tag(1)
            BudgetView()
                .tabItem { Label("Budget", systemImage: "chart.pie") }
                .tag(2)
            SkuldfriView()
                .tabItem { Label("Skuldfri", systemImage: "checkmark.seal") }
                .tag(3)
        }
        .sheet(isPresented: settingsRequester.binding) {
            NavigationStack { SettingsView() }
        }
        .onChange(of: economy.tabRequest) { tab in
            // A feature (e.g. the surplus banner) asked to switch tabs.
            guard let tab else { return }
            selection = tab.rawValue
            _ = EconomyStore.shared.consumeTabRequest()
        }
    }
}
