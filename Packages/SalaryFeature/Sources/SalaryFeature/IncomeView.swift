#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Combined income tab: net salary ("Nettolön") and parental-leave benefit
/// ("Föräldrapenning") are almost always mutually exclusive for a person, so
/// they live behind one persisted segmented switch instead of two tabs.
/// Only one is shown at a time; the choice is remembered via @AppStorage.
public struct IncomeView: View {
    /// "salary" or "parental".
    @AppStorage("incomeMode") private var mode: String = "salary"

    public init() {}

    public var body: some View {
        Group {
            if mode == "parental" {
                FkassaView(settings: CalcSettings.shared)
            } else {
                SalaryView()
            }
        }
        .safeAreaInset(edge: .top) {
            Picker("", selection: $mode) {
                Text(EconomyLocale.isSwedish ? "Nettolön" : "Net salary").tag("salary")
                Text(EconomyLocale.isSwedish ? "Föräldrapenning" : "Parental leave").tag("parental")
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
        }
    }
}
#endif
