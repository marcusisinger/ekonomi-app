#if os(iOS)
import SwiftUI
import EconomyKit

/// Combined income tab: net salary ("Nettolön") and parental-leave benefit
/// ("Föräldrapenning") are almost always mutually exclusive for a person, so
/// they live behind one switch instead of two tabs. Only one is shown at a
/// time; the choice is remembered via @AppStorage.
///
/// The household is shown as the navigation title (not tappable here —
/// households are switched and managed in Settings). The income type
/// (Nettolön / Föräldrapenning) and the selected member are both picked
/// from the navigation bar toolbar, on the left and right respectively.
/// The body follows below.
public struct IncomeView: View {
    /// "salary" or "parental".
    @AppStorage("incomeMode") private var mode: String = "salary"
    @State private var showMemberPicker = false
    @ObservedObject private var householdStore = HouseholdStore.shared
    @StateObject private var economy = EconomyStoreModel()
    @State private var apiStatusRevision = 0

    public init() {}

    private var isSwedish: Bool { economy.values.languageCode == "sv" }

    public var body: some View {
        NavigationStack {
            Group {
                if mode == "parental" {
                    FkassaView(settings: CalcSettings.shared, onApiStatusChange: {
                        apiStatusRevision += 1
                    })
                } else {
                    SalaryView(onApiStatusChange: {
                        apiStatusRevision += 1
                    })
                }
            }
            .navigationTitle(isSwedish ? "Inkomst" : "Income")
            .navSubtitle(householdSubtitle)
            .safeAreaInset(edge: .bottom) {
                lastFetchedCaption
            }
            // Always the large title, in both segments. Switching the
            // display mode between inline and large when toggling the
            // income type made the title and member picker jump.
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { incomeTypeMenu }
                if !householdStore.household.members.isEmpty {
                    ToolbarItem(placement: .primaryAction) { memberPickerButton }
                }
            }
        }
    }

    /// When the data feeding the current income type was last fetched.
    /// Salary uses Skatteverket tax tables; parental leave uses SCB's
    /// base amount (PBB). Same wording/format as Settings.
    private var lastFetchedCaption: some View {
        let _ = apiStatusRevision
        let id = mode == "parental" ? ApiStatus.scb : ApiStatus.skatteverket
        return HStack(spacing: 6) {
            Image(systemName: "clock.arrow.circlepath")
            Text(lastFetchedText(id))
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private func lastFetchedText(_ id: String) -> String {
        if let last = ApiStatus.lastSuccess(id) {
            return (isSwedish ? "Senast hämtad " : "Last fetched ") + last.formatted(.relative(presentation: .named))
        }
        return isSwedish ? "Aldrig hämtad" : "Never fetched"
    }

    /// Household name for the nav-bar subtitle (households are switched and
    /// managed in Settings, so this is display-only).
    private var householdSubtitle: String {
        let name = householdStore.household.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? (isSwedish ? "Hushåll" : "Household") : name
    }

    /// Income type switch (Nettolön / Föräldrapenning) in the top bar.
    /// A Menu instead of a segmented control: two long labels do not fit
    /// a toolbar, and the inset row above the large title overlapped it
    /// on iOS 26. The button shows the current type, like the member
    /// picker on the right.
    private var incomeTypeMenu: some View {
        Menu {
            Button {
                mode = "salary"
            } label: {
                if mode == "salary" {
                    Label(isSwedish ? "Nettolön" : "Net salary", systemImage: "checkmark")
                } else {
                    Text(isSwedish ? "Nettolön" : "Net salary")
                }
            }
            Button {
                mode = "parental"
            } label: {
                if mode == "parental" {
                    Label(isSwedish ? "Föräldrapenning" : "Parental leave", systemImage: "checkmark")
                } else {
                    Text(isSwedish ? "Föräldrapenning" : "Parental leave")
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(mode == "parental" ? (isSwedish ? "Föräldrapenning" : "Parental leave") : (isSwedish ? "Nettolön" : "Net salary"))
                Image(systemName: "chevron.down")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.semibold))
        }
        .accessibilityIdentifier("income-type-menu")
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
