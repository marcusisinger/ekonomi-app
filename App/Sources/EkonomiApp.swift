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
    /// Launch argument `-EkTab N` preselects a tab (0=Lön, 1=Budget, 2=Skuldfri).
    /// Used for screenshots/UI tests; harmless in normal use.
    @State private var selection: Int = {
        if let i = CommandLine.arguments.firstIndex(of: "-EkTab"),
           i + 1 < CommandLine.arguments.count,
           let n = Int(CommandLine.arguments[i + 1]), (0...2).contains(n) {
            return n
        }
        return 0
    }()

    var body: some View {
        TabView(selection: $selection) {
            SalaryView()
                .tabItem { Label("Lön", systemImage: "banknote") }
                .tag(0)
            BudgetView()
                .tabItem { Label("Budget", systemImage: "chart.pie") }
                .tag(1)
            SkuldfriView()
                .tabItem { Label("Skuldfri", systemImage: "checkmark.seal") }
                .tag(2)
        }
    }
}
