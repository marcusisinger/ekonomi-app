import SwiftUI
import SalaryFeature
import BudgetFeature
import SkuldfriFeature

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
    var body: some View {
        TabView {
            SalaryView()
                .tabItem { Label("Lön", systemImage: "banknote") }
            BudgetView()
                .tabItem { Label("Budget", systemImage: "chart.pie") }
            SkuldfriView()
                .tabItem { Label("Skuldfri", systemImage: "checkmark.seal") }
        }
    }
}
