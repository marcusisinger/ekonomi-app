#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Budget module — placeholder shell.
/// Views still to port from /root/git/budget-app: CategoryList, CategoryRow,
/// BalanceView and the editors; CategoryData persistence logic comes along too.
public struct BudgetView: View {
    public init() {}

    public var body: some View {
        VStack(spacing: 12) {
            Text("Budget")
                .font(.largeTitle.bold())
            Text("Port of budget-app in progress.")
                .foregroundStyle(.secondary)
        }
        .padding()
    }
}

#endif
