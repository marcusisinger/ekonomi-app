import Foundation

/// Which feature a budget row is linked to. Rows with a source are updated
/// automatically from the shared economy store; rows without one are manual.
public enum BudgetRowSource: String, Codable, CaseIterable, Sendable {
    case salary
    case loan
    case parentalLeave
}

/// App tabs, matching the RootTabView selection indices (0 = Lön, 1 = Budget, 2 = Skuldfri).
public enum EconomyTab: Int, Codable, CaseIterable, Sendable {
    case salary = 0
    case fkassa = 1
    case budget = 2
    case skuldfri = 3
}

/// The cross-feature snapshot published by the shared store. All values are optional:
/// a feature only publishes what it has actually computed.
public struct EconomyValues: Equatable, Sendable {
    /// Net salary per month (after tax), from the Salary tab.
    public var netSalaryMonthly: Int?
    /// Total monthly loan payment, from Skuldfri.
    public var loanPaymentMonthly: Double?
    /// Remaining debt across all loans.
    public var remainingDebt: Int?
    /// Parental benefit per month, when computed in F-kassan.
    public var parentalLeaveMonthly: Int?
    /// Budget balance (income minus expenses), from the Budget tab.
    public var budgetBalance: Int?

    /// A monthly income snapshot added from the Lön tab. Deliberately a plain
    /// value (not a link): the Budget tab turns each snapshot into a manual
    /// income row, so moving the salary ruler afterwards never changes it.
    public struct HouseholdIncomeSnapshot: Equatable, Sendable {
        public var amount: Int
        public var title: String

        public init(amount: Int, title: String) {
            self.amount = amount
            self.title = title
        }
    }

    public init(
        netSalaryMonthly: Int? = nil,
        loanPaymentMonthly: Double? = nil,
        remainingDebt: Int? = nil,
        parentalLeaveMonthly: Int? = nil,
        budgetBalance: Int? = nil
    ) {
        self.netSalaryMonthly = netSalaryMonthly
        self.loanPaymentMonthly = loanPaymentMonthly
        self.remainingDebt = remainingDebt
        self.parentalLeaveMonthly = parentalLeaveMonthly
        self.budgetBalance = budgetBalance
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

    private var observers: [UUID: (EconomyValues, EconomyTab?) -> Void] = [:]

    public init() {}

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

    /// Take all queued income snapshots (clears the queue).
    @discardableResult
    public func consumeIncomeSnapshots() -> [EconomyValues.HouseholdIncomeSnapshot] {
        guard !pendingIncomeSnapshots.isEmpty else { return [] }
        let snapshots = pendingIncomeSnapshots
        pendingIncomeSnapshots = []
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