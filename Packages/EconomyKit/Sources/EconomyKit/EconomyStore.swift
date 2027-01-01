import Foundation

/// Which feature a budget row is linked to. Rows with a source are updated
/// automatically from the shared economy store; rows without one are manual.
public enum BudgetRowSource: String, Codable, CaseIterable, Sendable, Identifiable {
    public var id: String { rawValue }
    case salary
    case loan
    case parentalLeave
}

/// Which part of a loan payment a linked budget row follows.
/// Loan links are split into interest and principal rows.
public enum BudgetRowPart: String, Codable, Hashable, Sendable {
    case interest
    case mortgage
}

/// App tabs, matching the RootTabView selection indices (0 = Hem, 1 = Inkomst,
/// 2 = Budget, 3 = Lån). Inkomst covers both net salary and parental leave
/// (one persisted switch).
public enum EconomyTab: Int, Codable, CaseIterable, Sendable {
    case overview = 0
    case salary = 1
    case budget = 2
    case skuldfri = 3
}

/// The cross-feature snapshot published by the shared store. All values are optional:
/// a feature only publishes what it has actually computed.
public struct EconomyValues: Equatable, Sendable {
    /// Explicit app language, persisted by the app and shared by all views.
    /// The device language is only the initial fallback.
    public var languageCode: String = String(Locale.preferredLanguages.first?.prefix(2) ?? "en")
    /// Global tip visibility, persisted in UserDefaults and shared by Settings and Home.
    public var tipsEnabled: Bool = true
    /// Home and Budget amounts are rounded for display. Stored Budget values
    /// and Loans calculations stay exact. The property name is retained for
    /// compatibility with the existing persisted preference key.
    public var roundHomeAmounts: Bool = true
    /// Use compact thousands on Home ("1 tkr" / "1k kr") instead of full amounts.
    public var abbreviateHomeAmounts: Bool = false
    /// Unix timestamp of the last amortization-tip dismissal; zero means never dismissed.
    public var amortizationTipDismissedAt: Double = 0
    /// A tip the user asked to prepare in the Loans tab. Cleared after apply/dismiss.
    public var pendingAmortizationSuggestion: SurplusSuggestion? = nil
    /// One loan's monthly payment, from Skuldfri (per-loan, so Budget can
    /// link a single named loan instead of the aggregate).
    public struct LoanPayment: Equatable, Sendable, Identifiable {
        public var id: UUID
        public var title: String
        public var monthly: Double
        /// First-year split of `monthly` into interest and principal, so a
        /// budget row can show Ränta and Amortering separately. Zero when
        /// the loan has not published a split yet.
        public var monthlyInterest: Double = 0
        public var monthlyMortgage: Double = 0
        public init(id: UUID, title: String, monthly: Double, monthlyInterest: Double = 0, monthlyMortgage: Double = 0) {
            self.id = id
            self.title = title
            self.monthly = monthly
            self.monthlyInterest = monthlyInterest
            self.monthlyMortgage = monthlyMortgage
        }
    }
    /// Total monthly loan payment, from Skuldfri.
    public var loanPaymentMonthly: Double?
    /// Per-loan monthly payments, from Skuldfri.
    public var loanPayments: [LoanPayment] = []
    /// Remaining loan schedules used to calculate extra-amortization impact.
    /// Published by SkuldfriCore; consumed by the shared surplus suggestion.
    public var loanAmortizationProfiles: [LoanAmortizationProfile] = []
    /// One year's loan payments across all loans: the monthly average payment
    /// (the year's total due divided by 12) and the end-of-year remaining debt.
    /// Published by Skuldfri from the aggregated payback schedule, keyed by
    /// offset from the current year (0 = this year); consumed by the Hem
    /// future simulation. The average also prorates partial first years.
    public struct LoanYear: Equatable, Sendable {
        public var monthlyPayment: Double
        public var owed: Int
        public init(monthlyPayment: Double, owed: Int) {
            self.monthlyPayment = monthlyPayment
            self.owed = owed
        }
    }
    /// Yearly loan schedule by offset from the current year.
    public var loanSchedule: [Int: LoanYear] = [:]
    /// Estimated pension accrual per month, summed over all household
    /// members: inkomstpension + premiepension + company pension.
    /// Accrual only — not cash. Published by the Lön tab's pension
    /// card; the Hem savings card shows it alongside real savings.
    public var pensionAccrualMonthly: Int?
    /// Interest tax deduction (ränteavdrag) per schedule offset:
    /// 30% of the interest paid that year on loans marked deductible
    /// only. Published by the Lån tab; the Hem savings card projects
    /// it alongside amortization and pension accrual.
    public var interestRebateByYear: [Int: Int] = [:]
    /// Remaining debt across all loans.
    public var remainingDebt: Int?
    /// Parental benefit per month, when computed in F-kassan.
    public var parentalLeaveMonthly: Int?
    /// Parental benefit per month for one household member, from F-kassan.
    /// Budget links a row to a specific person (by member id), so Marcus's
    /// and Eléni's benefits stay separate.
    public struct PersonBenefit: Equatable, Sendable, Identifiable {
        public var id: UUID
        public var name: String
        public var monthly: Int
        public init(id: UUID, name: String, monthly: Int) {
            self.id = id
            self.name = name
            self.monthly = monthly
        }
    }
    /// Per-person parental benefits, from F-kassan.
    public var parentalLeaveByPerson: [PersonBenefit] = []

    /// Records one person's computed benefit, keeping other people's
    /// benefits intact (two parents can be on leave at the same time).
    /// The aggregate `parentalLeaveMonthly` is kept as the sum of all
    /// per-person benefits, for member-less fallback rows.
    public mutating func upsertParentalBenefit(id: UUID, name: String, monthly: Int) {
        if let index = parentalLeaveByPerson.firstIndex(where: { $0.id == id }) {
            parentalLeaveByPerson[index] = PersonBenefit(id: id, name: name, monthly: monthly)
        } else {
            parentalLeaveByPerson.append(PersonBenefit(id: id, name: name, monthly: monthly))
        }
        parentalLeaveMonthly = parentalLeaveByPerson.reduce(0) { $0 + $1.monthly }
    }

    /// Drops one person's benefit (e.g. when their plan is reset) without
    /// touching the others, and recomputes the aggregate.
    public mutating func removeParentalBenefit(id: UUID) {
        parentalLeaveByPerson.removeAll { $0.id == id }
        parentalLeaveMonthly = parentalLeaveByPerson.isEmpty
            ? nil
            : parentalLeaveByPerson.reduce(0) { $0 + $1.monthly }
    }
    /// Disposable budget balance from the Budget tab. Negative
    /// means expenses and savings exceed income.
    public var budgetBalance: Int?
    /// Monthly income total, from the Budget tab (positive).
    public var budgetIncome: Int?
    /// Monthly expenses total, from the Budget tab (negative by convention,
    /// matching `Balance.expenses`).
    public var budgetExpenses: Int?
    /// Monthly expenses excluding loan-linked rows (negative by
    /// convention). The simulation inflates these with inflation and
    /// adds loan payments from `loanSchedule` instead, so loans are
    /// never double-counted or wrongly inflated.
    public var budgetExpensesExcludingLoans: Int?
    /// Monthly savings total from the Budget tab's Sparande section
    /// (positive). Already subtracted in `budgetBalance`; savings are
    /// a transfer, not spending. The simulation grows this with
    /// inflation and the Hem savings card projects it.
    public var budgetSavings: Int = 0
    /// Stable member identities for income already represented in the current
    /// household's budget (decoupled snapshots). Lets the Lön tab offer update
    /// instead of add without making salary a live link.
    public var incomePersonIDs: [UUID] = []

    /// A monthly income snapshot added from the Lön tab. Deliberately a plain
    /// value (not a link): the Budget tab turns each snapshot into a manual
    /// income row, so moving the salary ruler afterwards never changes it.
    public struct HouseholdIncomeSnapshot: Equatable, Sendable {
        public var amount: Int
        public var title: String
        public var householdID: UUID
        public var memberID: UUID

        public init(amount: Int, title: String, householdID: UUID, memberID: UUID) {
            self.amount = amount
            self.title = title
            self.householdID = householdID
            self.memberID = memberID
        }
    }

    public init(
        loanPaymentMonthly: Double? = nil,
        remainingDebt: Int? = nil,
        parentalLeaveMonthly: Int? = nil,
        budgetBalance: Int? = nil,
        loanPayments: [LoanPayment] = [],
        parentalLeaveByPerson: [PersonBenefit] = [],
        budgetIncome: Int? = nil,
        budgetExpenses: Int? = nil,
        budgetExpensesExcludingLoans: Int? = nil,
        loanSchedule: [Int: LoanYear] = [:],
        loanAmortizationProfiles: [LoanAmortizationProfile] = []
    ) {
        self.tipsEnabled = true
        self.roundHomeAmounts = true
        self.abbreviateHomeAmounts = false
        self.amortizationTipDismissedAt = 0
        self.pendingAmortizationSuggestion = nil
        self.loanPaymentMonthly = loanPaymentMonthly
        self.loanPayments = loanPayments
        self.loanAmortizationProfiles = loanAmortizationProfiles
        self.remainingDebt = remainingDebt
        self.parentalLeaveMonthly = parentalLeaveMonthly
        self.parentalLeaveByPerson = parentalLeaveByPerson
        self.budgetBalance = budgetBalance
        self.budgetIncome = budgetIncome
        self.budgetExpenses = budgetExpenses
        self.budgetExpensesExcludingLoans = budgetExpensesExcludingLoans
        self.loanSchedule = loanSchedule
    }
}

/// Plain-Swift shared store (no SwiftUI/Combine) so it compiles and is testable on Linux.
/// Views observe it through the Apple-guarded `EconomyStoreModel` shim.
/// All calls are expected from the main thread.
public final class EconomyStore {
    public static let shared = EconomyStore()

    public private(set) var values = EconomyValues()
    /// Income snapshots queued by the Lön tab; consumed by the Budget tab.
    /// Each snapshot is decoupled: it carries the net amount at add time.
    public private(set) var pendingIncomeSnapshots: [EconomyValues.HouseholdIncomeSnapshot] = []
    /// Set by a feature that wants another tab shown; consumed by RootTabView.
    public private(set) var pendingTabRequest: EconomyTab?
    /// In-memory flag set by the `-EkSeed` launch arg (screenshot/UI-test hook).
    public private(set) var demoSeeded = false

    private struct HouseholdSnapshot {
        let parentalLeaveByPerson: [EconomyValues.PersonBenefit]
        let parentalLeaveMonthly: Int?
        let pensionAccrualMonthly: Int?
    }

    private var activeHouseholdID: UUID?
    private var householdSnapshots: [UUID: HouseholdSnapshot] = [:]
    private var observers: [UUID: (EconomyValues, EconomyTab?) -> Void] = [:]
    private var defaults: UserDefaults?

    /// Independent stores start with defaults so tests do not depend on the
    /// host environment. The app explicitly restores its shared preferences.
    public init(defaults: UserDefaults? = nil) {
        self.defaults = defaults
        if let defaults {
            if defaults.object(forKey: "tipsEnabled") != nil {
                values.tipsEnabled = defaults.bool(forKey: "tipsEnabled")
            }
            if defaults.object(forKey: "roundHomeAmounts") != nil {
                values.roundHomeAmounts = defaults.bool(forKey: "roundHomeAmounts")
            }
            if defaults.object(forKey: "abbreviateHomeAmounts") != nil {
                values.abbreviateHomeAmounts = defaults.bool(forKey: "abbreviateHomeAmounts")
            }
            values.amortizationTipDismissedAt = defaults.double(forKey: "amortizationTipDismissedAt")
        }
    }

    /// Register an observer; returns a token for `removeObserver`. The block runs
    /// immediately with the current values.
    @discardableResult
    public func observe(_ block: @escaping (EconomyValues, EconomyTab?) -> Void) -> UUID {
        let token = UUID()
        observers[token] = block
        block(values, pendingTabRequest)
        return token
    }

    public func removeObserver(_ token: UUID) {
        observers.removeValue(forKey: token)
    }

    /// Mutate the snapshot; observers are notified only when something changed.
    public func update(_ mutate: (inout EconomyValues) -> Void) {
        var newValues = values
        mutate(&newValues)
        guard newValues != values else { return }
        if newValues.tipsEnabled != values.tipsEnabled {
            tipDefaults().set(newValues.tipsEnabled, forKey: "tipsEnabled")
        }
        if newValues.roundHomeAmounts != values.roundHomeAmounts {
            tipDefaults().set(newValues.roundHomeAmounts, forKey: "roundHomeAmounts")
        }
        if newValues.abbreviateHomeAmounts != values.abbreviateHomeAmounts {
            tipDefaults().set(newValues.abbreviateHomeAmounts, forKey: "abbreviateHomeAmounts")
        }
        if newValues.amortizationTipDismissedAt != values.amortizationTipDismissedAt {
            tipDefaults().set(newValues.amortizationTipDismissedAt, forKey: "amortizationTipDismissedAt")
        }
        values = newValues
        cacheActiveHousehold()
        notify()
    }

    private func cacheActiveHousehold() {
        guard let id = activeHouseholdID else { return }
        householdSnapshots[id] = HouseholdSnapshot(
            parentalLeaveByPerson: values.parentalLeaveByPerson,
            parentalLeaveMonthly: values.parentalLeaveMonthly,
            pensionAccrualMonthly: values.pensionAccrualMonthly)
    }

    /// Change the app language and notify all observing views.
    public func setLanguage(_ languageCode: String) {
        let normalized = languageCode.lowercased()
        guard normalized == "sv" || normalized == "en" else { return }
        update { $0.languageCode = normalized }
    }

    private func tipDefaults() -> UserDefaults {
        defaults ?? .standard
    }

    /// Restores the app's persisted tip preferences after process launch.
    public func restoreTipPreferences() {
        let defaults = tipDefaults()
        update {
            $0.tipsEnabled = defaults.object(forKey: "tipsEnabled") == nil
                ? true : defaults.bool(forKey: "tipsEnabled")
            $0.roundHomeAmounts = defaults.object(forKey: "roundHomeAmounts") == nil
                ? true : defaults.bool(forKey: "roundHomeAmounts")
            $0.abbreviateHomeAmounts = defaults.object(forKey: "abbreviateHomeAmounts") == nil
                ? false : defaults.bool(forKey: "abbreviateHomeAmounts")
            $0.amortizationTipDismissedAt = defaults.double(forKey: "amortizationTipDismissedAt")
        }
    }

    public func setTipsEnabled(_ enabled: Bool) {
        update { $0.tipsEnabled = enabled }
    }

    public func setRoundHomeAmounts(_ rounded: Bool) {
        update { $0.roundHomeAmounts = rounded }
    }

    public func setAbbreviateHomeAmounts(_ abbreviated: Bool) {
        update { $0.abbreviateHomeAmounts = abbreviated }
    }

    public func dismissAmortizationTip(at date: Date = Date()) {
        update {
            $0.amortizationTipDismissedAt = date.timeIntervalSince1970
            $0.pendingAmortizationSuggestion = nil
        }
    }

    /// Prepare a tip without changing any loan. LoanList opens the suggested
    /// extra-amortization value in the editor for explicit user confirmation.
    public func prepareAmortizationSuggestion(_ suggestion: SurplusSuggestion) {
        update { $0.pendingAmortizationSuggestion = suggestion }
    }

    public func clearAmortizationSuggestion() {
        update { $0.pendingAmortizationSuggestion = nil }
    }

    public func resetTipPreferences() {
        update {
            $0.tipsEnabled = true
            $0.roundHomeAmounts = true
            $0.abbreviateHomeAmounts = false
            $0.amortizationTipDismissedAt = 0
            $0.pendingAmortizationSuggestion = nil
        }
    }

    /// Switches the household-owned values without losing them when the user
    /// switches back. Other economy values remain shared across features.
    public func selectHousehold(id: UUID?) {
        guard id != activeHouseholdID else { return }
        cacheActiveHousehold()
        activeHouseholdID = id
        let snapshot = id.flatMap { householdSnapshots[$0] }
        var newValues = values
        newValues.parentalLeaveByPerson = snapshot?.parentalLeaveByPerson ?? []
        newValues.parentalLeaveMonthly = snapshot?.parentalLeaveMonthly
        newValues.pensionAccrualMonthly = snapshot?.pensionAccrualMonthly
        values = newValues
        notify()
    }

    /// Marks the store as demo-seeded; Budget uses this to auto-add linked rows
    /// so simulator screenshots show a fully integrated state.
    public func markDemoSeeded() {
        demoSeeded = true
    }

    /// Queue a decoupled income snapshot from the Lön tab. The Budget tab
    /// consumes queued snapshots into manual (unlinked) income rows.
    public func enqueueIncomeSnapshot(_ snapshot: EconomyValues.HouseholdIncomeSnapshot) {
        pendingIncomeSnapshots.append(snapshot)
        notify()
    }

    /// Take only queued snapshots for the selected household. Snapshots from
    /// another household remain queued until that household is selected again.
    @discardableResult
    public func consumeIncomeSnapshots(for householdID: UUID?) -> [EconomyValues.HouseholdIncomeSnapshot] {
        let snapshots = pendingIncomeSnapshots.filter { $0.householdID == householdID }
        pendingIncomeSnapshots.removeAll { $0.householdID == householdID }
        return snapshots
    }

    /// Ask RootTabView to switch to `tab` (e.g. "see the budget" from Skuldfri).
    public func requestTab(_ tab: EconomyTab) {
        guard pendingTabRequest != tab else { return }
        pendingTabRequest = tab
        notify()
    }

    /// RootTabView applies the request and clears it. Returns nil when there is none.
    @discardableResult
    public func consumeTabRequest() -> EconomyTab? {
        guard let tab = pendingTabRequest else { return nil }
        pendingTabRequest = nil
        notify()
        return tab
    }

    private func notify() {
        for block in observers.values {
            block(values, pendingTabRequest)
        }
    }
}