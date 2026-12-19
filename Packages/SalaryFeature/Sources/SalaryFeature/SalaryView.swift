#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Lön module — placeholder shell.
/// The tax-calculation core (Skatt.swift, ported from fkassa-app) already lives
/// in this module; the views still need porting: ContentView tabs, DayPlan,
/// CalcSettings and the sliding-ruler picker from /root/git/fkassa-app/salary.
public struct SalaryView: View {
    public init() {}

    public var body: some View {
        VStack(spacing: 12) {
            Text("Lön")
                .font(.largeTitle.bold())
            Text("Port of fkassa-app in progress — calculation core is already here.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .padding()
    }
}

#endif
