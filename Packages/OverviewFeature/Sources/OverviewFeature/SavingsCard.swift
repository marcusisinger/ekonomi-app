#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// "Sparande" card on Hem: how much the household effectively saves
/// each month, from four sources that all come from the shared
/// `EconomyValues` snapshot — debt reduction (amortization), the
/// interest tax deduction rebate (ränteavdrag), pension accrual
/// (inkomstpension + premiepension + company pension) and private
/// savings from Budget → Sparande. Pension accrual is not cash and
/// is labelled as such; the rebate arrives via the tax return.
public struct SavingsCard: View {
    let values: EconomyValues

    private var swedish: Bool { EconomyLocale.isSwedish }

    /// Monthly amortization: the drop in owed between the first two
    /// schedule years, spread over 12 months.
    private var monthlyAmortization: Int? {
        let sorted = values.loanSchedule.sorted { $0.key < $1.key }
        guard sorted.count >= 2 else { return nil }
        let drop = sorted[0].value.owed - sorted[1].value.owed
        return drop > 0 ? Int((Double(drop) / 12).rounded()) : nil
    }

    /// Monthly interest tax deduction rebate: the earliest year's
    /// annual rebate (30% of deductible interest) spread over 12.
    private var monthlyInterestRebate: Int? {
        guard let first = values.interestRebateByYear.min(by: { $0.key < $1.key }),
              first.value > 0 else { return nil }
        return Int((Double(first.value) / 12).rounded())
    }

    private var rows: [(label: String, value: Int, accrual: Bool)] {
        var result: [(String, Int, Bool)] = []
        if let amortization = monthlyAmortization {
            result.append((swedish ? "Amortering" : "Amortization", amortization, false))
        }
        if let rebate = monthlyInterestRebate {
            result.append((swedish ? "Ränteavdrag" : "Interest deduction", rebate, false))
        }
        if let pension = values.pensionAccrualMonthly {
            result.append((swedish ? "Pensionsavsättning" : "Pension accrual", pension, true))
        }
        if values.budgetSavings > 0 {
            let savings = values.budgetSavings
            result.append((swedish ? "Sparande i Budget" : "Savings in Budget", savings, false))
        }
        return result
    }

    private var total: Int { rows.reduce(0) { $0 + $1.value } }

    public var hasData: Bool { !rows.isEmpty }

    public var body: some View {
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(swedish ? "Sparande" : "Savings").font(.headline)
                    Spacer()
                    Text("\(EconomyLocale.kr(total)) \(swedish ? "kr/mån" : "kr/mo")")
                        .font(.subheadline.weight(.semibold))
                }
                ForEach(rows, id: \.label) { row in
                    HStack {
                        Text(row.label)
                            .font(.footnote).foregroundStyle(.secondary)
                        Spacer()
                        Text("\(EconomyLocale.kr(row.value)) \(swedish ? "kr" : "kr")")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                Text(swedish
                     ? "Pensionsavsättningen är uppskattad och är inte pengar du kan röra vid. Ränteavdraget kommer tillbaka via skattedeklarationen."
                     : "Pension accrual is an estimate and not money you can touch. The interest deduction comes back through the tax return.")
                    .font(.footnote).foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }
        }
    }
}
#endif
