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
/// the income type as a segmented control showing both options. The
/// selected member is picked from the navigation bar toolbar. The body
/// follows below.
public struct IncomeView: View {
    /// "salary" or "parental".
    @AppStorage("incomeMode") private var mode: String = "salary"
    @State private var showMemberPicker = false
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
                // control, now full width — the member picker moved into
                // the navigation bar toolbar (like every other tab's
                // controls), which frees this row up.
                // Background only on the picker itself, not the padded
                // container: a .background(.bar) on the container paints
                // over the large-title slot in iOS 26, hiding the
                // navigation title (verified by screenshot).
                incomeTypePicker
                    .background(.bar)
                    .frame(maxWidth: .infinity)
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .navigationTitle(isSwedish ? "Inkomst" : "Income")
            .navSubtitle(householdSubtitle)
            // Always the large title, in both segments. Switching the
            // display mode between inline and large when toggling the
            // income type made the title and member picker jump.
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            .toolbar {
                if !householdStore.household.members.isEmpty {
                    ToolbarItem(placement: .primaryAction) { memberPickerButton }
                }
            }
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

    private var memberPickerButton: some View {
        // A Menu in the toolbar collapses to an icon-only glass button on
        // iOS 26, hiding whose income is shown. A Button keeps its text
        // label; the member list opens as a confirmation dialog.
        Button {
            showMemberPicker = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "person.fill")
                Text(householdStore.selectedMember?.name ?? (isSwedish ? "Person" : "Person"))
                Image(systemName: "chevron.down")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.semibold))
        }
        .accessibilityIdentifier("member-menu")
        .confirmationDialog(isSwedish ? "Välj person" : "Choose person", isPresented: $showMemberPicker) {
            ForEach(householdStore.household.members) { member in
                Button {
                    householdStore.selectMember(id: member.id)
                } label: {
                    if householdStore.selectedMemberID == member.id {
                        Label(member.name, systemImage: "checkmark")
                    } else {
                        Text(member.name)
                    }
                }
            }
            Button(isSwedish ? "Avbryt" : "Cancel", role: .cancel) {}
        }
    }

}
#endif
