#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Combined income tab: net salary ("Nettolön") and parental-leave benefit
/// ("Föräldrapenning") are almost always mutually exclusive for a person, so
/// they live behind one switch instead of two tabs. Only one is shown at a
/// time; the choice is remembered via @AppStorage.
///
/// The top bar shows the current context — household (via HouseholdBar),
/// the selected member, and the income type — as compact menu chips, so the
/// pickers no longer take up two rows of segmented controls.
public struct IncomeView: View {
    /// "salary" or "parental".
    @AppStorage("incomeMode") private var mode: String = "salary"
    @ObservedObject private var householdStore = HouseholdStore.shared

    public init() {}

    private var isSwedish: Bool { EconomyLocale.isSwedish }

    public var body: some View {
        Group {
            if mode == "parental" {
                FkassaView(settings: CalcSettings.shared)
            } else {
                SalaryView()
            }
        }
        .safeAreaInset(edge: .top) {
            HStack(spacing: 8) {
                HouseholdBar()
                if !householdStore.household.members.isEmpty {
                    memberMenu
                }
                Spacer()
                incomeTypeMenu
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
        }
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
            Label(householdStore.selectedMember?.name ?? (isSwedish ? "Person" : "Person"),
                  systemImage: "person.fill")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(.secondarySystemBackground), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var incomeTypeMenu: some View {
        Menu {
            Button {
                mode = "salary"
            } label: {
                Label(isSwedish ? "Nettolön" : "Net salary",
                      systemImage: mode == "salary" ? "checkmark" : "banknote")
            }
            Button {
                mode = "parental"
            } label: {
                Label(isSwedish ? "Föräldrapenning" : "Parental leave",
                      systemImage: mode == "parental" ? "checkmark" : "baby")
            }
        } label: {
            Label(mode == "parental"
                    ? (isSwedish ? "Föräldrapenning" : "Parental leave")
                    : (isSwedish ? "Nettolön" : "Net salary"),
                  systemImage: mode == "parental" ? "baby" : "banknote")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(.secondarySystemBackground), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}
#endif
