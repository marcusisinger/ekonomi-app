#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Skuldfri module — placeholder shell.
/// Views still to port from /root/git/loan-app: CostView, BillRow/CostRow,
/// Onboarding and the amortization/annuity tip cards.
public struct SkuldfriView: View {
    public init() {}

    public var body: some View {
        VStack(spacing: 12) {
            Text("Skuldfri")
                .font(.largeTitle.bold())
            Text("Port of loan-app in progress.")
                .foregroundStyle(.secondary)
        }
        .padding()
    }
}

#endif
