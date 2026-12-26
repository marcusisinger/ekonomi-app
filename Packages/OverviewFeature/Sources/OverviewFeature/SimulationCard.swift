import SwiftUI
import EconomyKit

/// User-editable assumptions for the Hem future simulation, persisted to
/// UserDefaults (same pattern as `CalcSettings`).
@Observable
public final class SimulationSettings {
    private enum Keys {
        static let salaryGrowth = "ek.sim.salaryGrowth"
        static let inflation = "ek.sim.inflation"
        static let horizonYears = "ek.sim.horizonYears"
    }

    public var salaryGrowth: Double { didSet { UserDefaults.standard.set(salaryGrowth, forKey: Keys.salaryGrowth) } }
    public var inflation: Double { didSet { UserDefaults.standard.set(inflation, forKey: Keys.inflation) } }
    public var horizonYears: Int { didSet { UserDefaults.standard.set(horizonYears, forKey: Keys.horizonYears) } }

    public init() {
        salaryGrowth = UserDefaults.standard.object(forKey: Keys.salaryGrowth) as? Double ?? 2.5
        inflation = UserDefaults.standard.object(forKey: Keys.inflation) as? Double ?? 2.0
        horizonYears = UserDefaults.standard.object(forKey: Keys.horizonYears) as? Int ?? 10
    }

    public var assumptions: SimulationAssumptions {
        SimulationAssumptions(salaryGrowth: salaryGrowth, inflation: inflation, horizonYears: horizonYears).clamped()
    }
}

/// "Framtidsprognos" card on Hem: projects income and expenses N years
/// out from the shared `EconomyValues` snapshot. Loan payments and debt
/// come from the published loan schedule, not from inflation. The card
/// shows the end state and a few milestones; the gear sheet holds the
/// assumptions and the full year-by-year table.
public struct FutureSimulationCard: View {
    let values: EconomyValues
    let settings: SimulationSettings
    @State private var showSettings = false

    private var swedish: Bool { EconomyLocale.isSwedish }
    private var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    private var projection: [SimulationYear]? {
        guard let income = values.budgetIncome,
              let expenses = values.budgetExpensesExcludingLoans else { return nil }
        return FutureSimulation.project(
            monthlyIncome: income,
            monthlyExpensesExcludingLoans: -expenses, // stored negative by convention
            loanSchedule: values.loanSchedule,
            assumptions: settings.assumptions,
            monthlySavings: values.budgetSavings)
    }

    public var body: some View {
        if let years = projection, let last = years.last {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(swedish ? "Framtidsprognos" : "Future outlook")
                        .font(.headline)
                    Spacer()
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel(swedish ? "Ändra antaganden" : "Change assumptions")
                }
                .sheet(isPresented: $showSettings) {
                    SimulationSettingsSheet(values: values, settings: settings)
                }

                headline(last: last)

                Divider()

                ForEach(milestones(in: years)) { year in
                    milestoneRow(year)
                }

                Text(assumptionsFootnote)
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
    }

    private func headline(last: SimulationYear) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(swedish
                 ? "Om \(settings.horizonYears) år (\(currentYear + settings.horizonYears)):"
                 : "In \(settings.horizonYears) years (\(currentYear + settings.horizonYears)):")
                .font(.subheadline).foregroundStyle(.secondary)
            Text("\(EconomyLocale.kr(last.surplus)) kr \(swedish ? "i månadsöverskott" : "monthly surplus")")
                .font(.title3.bold())
            Text(swedish
                 ? "Sparat totalt: \(EconomyLocale.kr(last.cumulativeSurplus)) kr"
                 : "Saved in total: \(EconomyLocale.kr(last.cumulativeSurplus)) kr")
                .font(.subheadline).foregroundStyle(.secondary)
            if let debtFree = FutureSimulation.debtFreeOffset(in: projection ?? []) {
                Text(swedish
                     ? "Skuldfri \(currentYear + debtFree)"
                     : "Debt-free \(currentYear + debtFree)")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    /// Current year, a midpoint, and the horizon year.
    private func milestones(in years: [SimulationYear]) -> [SimulationYear] {
        guard let last = years.last else { return [] }
        var offsets = [0]
        if last.offset >= 5 { offsets.append(last.offset / 2) }
        offsets.append(last.offset)
        return offsets.compactMap { offset in years.first(where: { $0.offset == offset }) }
    }

    private func milestoneRow(_ year: SimulationYear) -> some View {
        HStack {
            Text(yearLabel(year.offset))
                .font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Text("\(EconomyLocale.kr(year.surplus)) kr \(swedish ? "/mån" : "/mo")")
                .font(.subheadline)
                .foregroundColor(year.surplus >= 0 ? .green : .red)
                .fontWeight(.semibold)
        }
    }

    private func yearLabel(_ offset: Int) -> String {
        offset == 0
            ? (swedish ? "I år" : "This year")
            : "\(swedish ? "Om" : "In") \(offset) \(swedish ? "år" : "y") (\(currentYear + offset))"
    }

    private var assumptionsFootnote: String {
        swedish
            ? "Lön +\(rateText(settings.salaryGrowth)) %/år, inflation \(rateText(settings.inflation)) %/år. Lånebetalningar enligt låneschemat."
            : "Salary +\(rateText(settings.salaryGrowth)) %/yr, inflation \(rateText(settings.inflation)) %/yr. Loan payments follow the loan schedule."
    }

    private func rateText(_ rate: Double) -> String {
        rate == rate.rounded() ? "\(Int(rate))" : "\(rate)"
    }
}

/// Settings sheet for the simulation: assumption steppers plus the full
/// year-by-year projection.
struct SimulationSettingsSheet: View {
    let values: EconomyValues
    @Bindable var settings: SimulationSettings

    private var swedish: Bool { EconomyLocale.isSwedish }
    private var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    private var projection: [SimulationYear] {
        FutureSimulation.project(
            monthlyIncome: values.budgetIncome ?? 0,
            monthlyExpensesExcludingLoans: -(values.budgetExpensesExcludingLoans ?? 0),
            loanSchedule: values.loanSchedule,
            assumptions: settings.assumptions,
            monthlySavings: values.budgetSavings)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(swedish ? "Antaganden" : "Assumptions") {
                    Stepper(swedish ? "Lönstillväxt" : "Salary growth",
                            value: $settings.salaryGrowth, in: -5...10, step: 0.5)
                    Stepper(swedish ? "Inflation" : "Inflation",
                            value: $settings.inflation, in: -2...10, step: 0.5)
                    Stepper(swedish ? "Horisont" : "Horizon",
                            value: $settings.horizonYears, in: 1...30, step: 1)
                    Text(swedish
                         ? "Lånebetalningar och kvarvarande skuld följer låneschemat i Lån-fliken."
                         : "Loan payments and remaining debt follow the loan schedule in the Loans tab.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section(swedish ? "År för år" : "Year by year") {
                    ForEach(projection) { year in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(year.offset == 0
                                 ? "\(swedish ? "I år" : "This year") (\(currentYear))"
                                 : "\(currentYear + year.offset)")
                                .font(.subheadline.bold())
                            Text(swedish
                                 ? "Inkomst \(EconomyLocale.kr(year.income)) kr · Utgifter \(EconomyLocale.kr(year.expenses)) kr · Lån \(EconomyLocale.kr(Int(year.loanPayment.rounded()))) kr"
                                 : "Income \(EconomyLocale.kr(year.income)) kr · Expenses \(EconomyLocale.kr(year.expenses)) kr · Loan \(EconomyLocale.kr(Int(year.loanPayment.rounded()))) kr")
                                .font(.footnote).foregroundStyle(.secondary)
                            Text(swedish
                                 ? "Överskott \(EconomyLocale.kr(year.surplus)) kr/mån · Skuld \(EconomyLocale.kr(year.remainingDebt)) kr"
                                 : "Surplus \(EconomyLocale.kr(year.surplus)) kr/mo · Debt \(EconomyLocale.kr(year.remainingDebt)) kr")
                                .font(.footnote)
                                .foregroundColor(year.surplus >= 0 ? .green : .red)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            .navigationTitle(swedish ? "Framtidsprognos" : "Future outlook")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(swedish ? "Klar" : "Done") {}
                }
            }
        }
    }
}
