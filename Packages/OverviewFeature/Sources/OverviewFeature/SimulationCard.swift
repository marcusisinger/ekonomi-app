#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
#if os(iOS)
import SlidingRuler
#endif

func simulationErrorText(_ error: FutureSimulationError, swedish: Bool) -> String {
    switch error {
    case .negativeIncome:
        return swedish ? "Negativ inkomst kan inte prognostiseras. Kontrollera Budget." : "Income cannot be negative. Check Budget."
    case .negativeExpenses:
        return swedish ? "Utgifterna exklusive lån måste vara positiva. Kontrollera Budget." : "Expenses excluding loans must be positive. Check Budget."
    case .negativeSavings:
        return swedish ? "Sparandet kan inte vara negativt." : "Savings cannot be negative."
    case .incompleteBudget:
        return swedish ? "Budget saknar inkomst eller utgifter. Lägg till budgetdata först." : "Budget income or expenses are missing. Add budget data first."
    case .invalidLoanSchedule:
        return swedish ? "Låneschemat innehåller negativa betalningar eller skulder. Kontrollera Lån-fliken." : "The loan schedule contains negative payments or debt. Check the Loans tab."
    case .missingLoanSchedule(let offsets):
        let list = offsets.map { String($0) }.joined(separator: ", ")
        return swedish
            ? "Låneschemat saknar år: \(list). Kontrollera Lån-fliken."
            : "The loan schedule is missing years: \(list). Check the Loans tab."
    case .unexpected:
        return swedish
            ? "Prognosen kunde inte beräknas. Kontrollera Budget och Lån."
            : "The forecast could not be calculated. Check Budget and Loans."
    }
}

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

    private var projection: Result<[SimulationYear], FutureSimulationError> {
        guard let income = values.budgetIncome,
              let expenses = values.budgetExpensesExcludingLoans else {
            return .failure(.incompleteBudget)
        }
        do {
            return .success(try FutureSimulation.project(
                monthlyIncome: income,
                monthlyExpensesExcludingLoans: abs(expenses), // Budget stores expenses as negative; simulation requires a positive magnitude.
                loanSchedule: values.loanSchedule,
                assumptions: settings.assumptions,
                monthlySavings: values.budgetSavings))
        } catch let error as FutureSimulationError {
            return .failure(error)
        } catch {
            return .failure(.unexpected(String(describing: error)))
        }
    }

    public var body: some View {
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
                SimulationSettingsSheet(
                    values: values,
                    settings: settings,
                    dismissSheet: { showSettings = false }
                )
            }

            switch projection {
            case .success(let years):
                if let last = years.last {
                    headline(last: last, years: years)
                    Divider()
                    ForEach(milestones(in: years)) { year in
                        milestoneRow(year)
                    }
                }
            case .failure(let error):
                Text(simulationErrorText(error, swedish: swedish))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            #if os(iOS)
            Text(swedish ? "Dra för att utforska åren" : "Slide to explore years")
                .font(.footnote)
                .foregroundStyle(.secondary)
            // Ten-year cells and ten fractions give yearly ticks, with
            // major ticks every 10 years and yearly snapping/haptics.
            SlidingRuler(
                value: Binding(
                    get: { Double(settings.horizonYears) },
                    set: { settings.horizonYears = Int($0.rounded()) }
                ),
                in: 1...30,
                step: 10,
                snap: .fraction,
                tick: .fraction,
                formatter: NumberFormatter()
            )
            .accessibilityLabel(swedish ? "Prognosår" : "Forecast year")
            .accessibilityValue("\(currentYear + settings.horizonYears)")
            .accessibilityIdentifier("future-simulation-year-ruler")
            #endif

            Text(assumptionsFootnote)
                .font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private func headline(last: SimulationYear, years: [SimulationYear]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(swedish
                 ? "Om \(settings.horizonYears) år (\(currentYear + settings.horizonYears)):"
                 : "In \(settings.horizonYears) years (\(currentYear + settings.horizonYears)):")
                .font(.subheadline).foregroundStyle(.secondary)
            Text(EconomyLocale.overviewAmount(last.surplus, suffix: swedish ? "kr i månadsöverskott" : "kr monthly surplus"))
                .font(.title3.bold())
            Text(swedish
                 ? "Sparat totalt: \(EconomyLocale.overviewAmount(last.cumulativeSavings))"
                 : "Saved in total: \(EconomyLocale.overviewAmount(last.cumulativeSavings))")
                .font(.subheadline).foregroundStyle(.secondary)
            if let debtFree = FutureSimulation.debtFreeOffset(in: years) {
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
            Text(EconomyLocale.overviewAmount(year.surplus, suffix: swedish ? "kr/mån" : "kr/mo"))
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
    let dismissSheet: () -> Void

    private var swedish: Bool { EconomyLocale.isSwedish }

    private func percentText(_ rate: Double) -> String {
        let number = rate == rate.rounded() ? "\(Int(rate))" : "\(rate)"
        return swedish ? "\(number) %" : "\(number)%"
    }
    private var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    private var projection: Result<[SimulationYear], FutureSimulationError> {
        guard let income = values.budgetIncome,
              let expenses = values.budgetExpensesExcludingLoans else {
            return .failure(.incompleteBudget)
        }
        do {
            return .success(try FutureSimulation.project(
                monthlyIncome: income,
                monthlyExpensesExcludingLoans: abs(expenses), // Budget stores expenses as negative; simulation requires a positive magnitude.
                loanSchedule: values.loanSchedule,
                assumptions: settings.assumptions,
                monthlySavings: values.budgetSavings))
        } catch let error as FutureSimulationError {
            return .failure(error)
        } catch {
            return .failure(.unexpected(String(describing: error)))
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(swedish ? "Antaganden" : "Assumptions") {
                    Stepper("\(swedish ? "Lönstillväxt" : "Salary growth"): \(percentText(settings.salaryGrowth))",
                            value: $settings.salaryGrowth, in: -5...10, step: 0.5)
                    Stepper("\(swedish ? "Inflation" : "Inflation"): \(percentText(settings.inflation))",
                            value: $settings.inflation, in: -2...10, step: 0.5)
                    #if os(macOS)
                    Stepper("\(swedish ? "Horisont" : "Horizon"): \(settings.horizonYears) \(swedish ? "år" : "years")",
                            value: $settings.horizonYears, in: 1...30, step: 1)
                    #endif
                    Text(swedish
                         ? "Lånebetalningar och kvarvarande skuld följer låneschemat i Lån-fliken."
                         : "Loan payments and remaining debt follow the loan schedule in the Loans tab.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section(swedish ? "År för år" : "Year by year") {
                    switch projection {
                    case .success(let years):
                        ForEach(years) { year in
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
                    case .failure(let error):
                        Text(simulationErrorText(error, swedish: swedish))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(swedish ? "Framtidsprognos" : "Future outlook")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(swedish ? "Klar" : "Done") {
                        dismissSheet()
                    }
                }
            }
        }
    }
}
#endif
