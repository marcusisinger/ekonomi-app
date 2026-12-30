#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import BudgetFeature
import SkuldfriCore

/// The landing tab (Hem): one glance at the household — this month's
/// projection from Budget, plus the shared totals published by each feature.
/// Nothing is computed here from raw data; every number comes from
/// `EconomyValues`, so this screen can never disagree with the tabs it sums.
public struct OverviewView: View {
    @StateObject private var economy = EconomyStoreModel()
    @ObservedObject private var householdStore = HouseholdStore.shared
    @State private var simulationSettings = SimulationSettings()
    @AppStorage("tipsEnabled") private var tipsEnabled = true
    @AppStorage("amortizationTipDismissedAt") private var amortizationTipDismissedAt: Double = 0

    private var swedish: Bool { EconomyLocale.isSwedish }
    private var values: EconomyValues { economy.values }

    public init() {}

    public var body: some View {
        NavigationStack {
            List {
                if hasBudgetTotals {
                    Section {
                        CurrentMonthCard(
                            balance: Balance(income: values.budgetIncome ?? 0,
                                             expenses: values.budgetExpenses ?? 0,
                                             savings: values.budgetSavings),
                            progress: monthProgress(),
                            monthTitle: monthTitle)
                    } header: {
                        Text(swedish ? "Den här månaden" : "This month")
                            .font(.callout).foregroundColor(.secondary).fontWeight(.bold)
                    }
                }

                if tipsEnabled,
                   TipSchedule.shouldShow(dismissedAt: amortizationTipDismissedAt),
                   let suggestion = extraAmortizationSuggestion(
                    balance: values.budgetBalance,
                    loanPaymentMonthly: values.loanPaymentMonthly,
                    loanProfiles: values.loanAmortizationProfiles
                ) {
                    Section {
                        SurplusBanner(suggestion: suggestion, targetTab: .skuldfri,
                                      targetTitle: swedish ? "Lån" : "Loans",
                                      onDismiss: {
                            amortizationTipDismissedAt = Date().timeIntervalSince1970
                        })
                    }
                }

                if hasHouseholdTotals {
                    Section {
                        if let income = values.budgetIncome {
                            householdRow(swedish ? "Inkomster" : "Income",
                                         value: "\(EconomyLocale.kr(income)) kr", color: .green)
                        }
                        if let expenses = values.budgetExpenses {
                            householdRow(swedish ? "Utgifter" : "Expenses",
                                         value: "\(EconomyLocale.kr(-expenses)) kr", color: .red)
                        }
                        if let loans = values.loanPaymentMonthly, loans > 0 {
                            householdRow(swedish ? "Lånebetalningar" : "Loan payments",
                                         value: "\(EconomyLocale.kr(Int(loans.rounded()))) kr", color: .primary)
                        }
                        if let benefit = values.parentalLeaveMonthly {
                            householdRow(swedish ? "Föräldrapenning" : "Parental leave",
                                         value: "\(EconomyLocale.kr(benefit)) kr", color: .green)
                        }
                        if let debt = values.remainingDebt {
                            householdRow(swedish ? "Kvarvarande skuld" : "Remaining debt",
                                         value: "\(EconomyLocale.kr(debt)) kr", color: .primary)
                        }
                    } header: {
                        Text(swedish ? "Hushållet" : "Household")
                            .font(.callout).foregroundColor(.secondary).fontWeight(.bold)
                    }
                }

                if !hasAnyData {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(swedish ? "Välkommen till Riksdaler!" : "Welcome to Riksdaler!")
                                .font(.headline)
                            Text(swedish
                                 ? "Här ser du en snabb överblick över hushållet. Börja med att lägga till din inkomst under Inkomst och dina utgifter under Budget."
                                 : "This is your household at a glance. Start by adding your income under Income and your expenses under Budget.")
                                .font(.body).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }

                if SavingsCard(values: values).hasData {
                    Section {
                        SavingsCard(values: values)
                    } header: {
                        Text(swedish ? "Sparande" : "Savings")
                            .font(.callout).foregroundColor(.secondary).fontWeight(.bold)
                    }
                }

                Section {
                    FutureSimulationCard(values: values, settings: simulationSettings)
                } header: {
                    Text(swedish ? "Framtidsprognos" : "Future outlook")
                        .font(.callout).foregroundColor(.secondary).fontWeight(.bold)
                }

                Section {
                    quickLink(tab: .salary, title: swedish ? "Inkomst" : "Income",
                              systemImage: "banknote")
                    quickLink(tab: .budget, title: "Budget", systemImage: "chart.pie")
                    quickLink(tab: .skuldfri, title: swedish ? "Lån" : "Loans",
                              systemImage: "checkmark.seal")
                } header: {
                    Text(swedish ? "Gå till" : "Go to")
                        .font(.callout).foregroundColor(.secondary).fontWeight(.bold)
                }
            }
            .navigationTitle(swedish ? "Hem" : "Home")
            .navSubtitle(householdSubtitle)
        }
    }

    private var householdSubtitle: String {
        let name = householdStore.household.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? (swedish ? "Hushåll" : "Household") : name
    }

    private func householdRow(_ title: String, value: String, color: Color) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).foregroundColor(color).fontWeight(.semibold)
        }
    }

    private func quickLink(tab: EconomyTab, title: String, systemImage: String) -> some View {
        Button {
            EconomyStore.shared.requestTab(tab)
        } label: {
            HStack {
                Label(title, systemImage: systemImage)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
        }
    }

    private var hasBudgetTotals: Bool {
        values.budgetIncome != nil || values.budgetExpenses != nil
    }

    private var hasHouseholdTotals: Bool {
        hasBudgetTotals || values.loanPaymentMonthly != nil
            || values.parentalLeaveMonthly != nil || values.remainingDebt != nil
    }

    private var hasAnyData: Bool { hasHouseholdTotals }

    private var monthTitle: String {
        let f = DateFormatter()
        f.locale = swedish ? Locale(identifier: "sv_SE") : Locale(identifier: "en_US")
        f.dateFormat = "MMMM yyyy"
        return f.string(from: Date())
    }
}
#endif
