#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Combined income tab: net salary ("Nettolön") and parental-leave benefit
/// ("Föräldrapenning") are almost always mutually exclusive for a person, so
/// they live behind one switch instead of two tabs. Only one is shown at a
/// time; the choice is remembered via @AppStorage.
///
/// Header tiers, top to bottom: the household as a plain title (not
/// tappable here — households are switched and managed in Settings), then
/// the income type as a segmented control showing both options, then the
/// selected member as a dropdown. The body follows below.
public struct IncomeView: View {
    /// "salary" or "parental".
    @AppStorage("incomeMode") private var mode: String = "salary"
    @ObservedObject private var householdStore = HouseholdStore.shared

    public init() {}

    private var isSwedish: Bool { EconomyLocale.isSwedish }

    public var body: some View {
        NavigationStack {
            Group {
                if mode == "parental" {
                    FkassaView(settings: CalcSettings.shared)
                } else {
                    SalaryView()
                }
            }
            .safeAreaInset(edge: .top) {
                // Tier 2: both income types visible at once as a segmented
                // control. The tab title (Inkomst) and household name live
                // in the navigation bar, like every other tab.
                HStack(spacing: 8) {
                    incomeTypePicker
                    Spacer()
                    if !householdStore.household.members.isEmpty {
                        memberMenu
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
            }
            .navigationTitle(isSwedish ? "Inkomst" : "Income")
            .navSubtitle(householdSubtitle)
        }
    }

    /// Household name for the nav-bar subtitle (households are switched and
    /// managed in Settings, so this is display-only).
    private var householdSubtitle: String {
        let name = householdStore.household.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? (isSwedish ? "Hushåll" : "Household") : name
    }

    /// Tier 2: both income types visible at once as a segmented control.
    private var incomeTypePicker: some View {
        Picker("", selection: $mode) {
            Text(isSwedish ? "Nettolön" : "Net salary").tag("salary")
            Text(isSwedish ? "Föräldrapenning" : "Parental leave").tag("parental")
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .accessibilityIdentifier("income-type-picker")
    }

    private var memberMenu: some View {
        Menu {
            ForEach(householdStore.household.members) { member in
                Button {
                    householdStore.selectMember(id: member.id)
                } label: {
                    Label(member.name, systemImage: householdStore.selectedMemberID == member.id ? "checkmark" : "person")
                }
            }
        } label: {
            HStack(spacing: 6) {
                Label(householdStore.selectedMember?.name ?? (isSwedish ? "Person" : "Person"),
                      systemImage: "person.fill")
                Image(systemName: "chevron.down")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color(.secondarySystemBackground), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("member-menu")
    }


}
#endif
