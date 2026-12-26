#if os(iOS)
import SwiftUI
import EconomyKit

/// Lön tab content: the salary ruler centered vertically in the available
/// space. The Settings gear lives in IncomeView's top header (the shared
/// safeAreaInset). The tax-table fetch that used to live in SkatteView
/// happens here so SalaryInput2 always has the kolumner it needs. All
/// user-configurable parameters now live in Settings; this view only reads
/// them from CalcSettings.
struct NewContentView: View {
    var settings: CalcSettings
    @State private var skattekolumner: SkattekolumnRow? = nil
    @ObservedObject private var householdStore = HouseholdStore.shared
    private let skatteverket = Skatt()

    /// Church-tax flag of the picked member (shared default when the
    /// member has no own value) — the tax tables differ by kyrka, so
    /// the fetch must follow the member, not a global toggle.
    private var effectiveKyrka: Bool {
        settings.kyrka(forMemberID: householdStore.selectedMember?.id)
    }

    init(settings: CalcSettings) {
        self.settings = settings
        // Paint instantly from the disk cache; `.task` refreshes in the background.
        _skattekolumner = State(initialValue: Skatt.cachedKolumner(kommun: settings.kommun, kyrka: settings.kyrka(forMemberID: HouseholdStore.shared.selectedMember?.id), år: settings.år))
    }

    var body: some View {
        // Scrollable: the summary, amounts, ruler and pension card
        // overflow the screen on smaller devices. Without a ScrollView
        // the stack was laid out with an unbounded width proposal, so
        // long footnote texts stayed on one line and got clipped, and
        // the bottom overflowed under the tab bar.
        ScrollView {
            SalaryInput2(settings: settings, skattekolumner: skattekolumner)
                .frame(maxWidth: .infinity, alignment: .top)
                .padding(.top, 12)
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: "\(settings.kommun)-\(effectiveKyrka)-\(settings.år)-\(householdStore.selectedMemberID?.uuidString ?? "none")") {
            await refetchKolumner()
        }
    }

    private func refetchKolumner() async {
        guard !settings.kommun.isEmpty else { return }
        do {
            let (tabellnr, _, _, _, _) = try await skatteverket.getSkattetabell(
                kommun: settings.kommun, kyrka: effectiveKyrka, år: settings.år)
            if tabellnr > 0 {
                skattekolumner = try await skatteverket.getSkattekolumner(tabell: tabellnr, år: settings.år)
            } else {
                skattekolumner = nil
            }
        } catch {
            skattekolumner = nil
        }
    }
}

struct NewContentView_Previews: PreviewProvider {
    static var previews: some View {
        NewContentView(settings: CalcSettings())
    }
}

#endif