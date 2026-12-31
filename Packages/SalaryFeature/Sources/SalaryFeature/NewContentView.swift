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
    @State private var skattekolumner: Skattekolumn? = nil
    @State private var kolumnerPossibleStale = false
    @ObservedObject private var householdStore = HouseholdStore.shared
    @StateObject private var economy = EconomyStoreModel()
    private let skatteverket = Skatt()
    private let onApiStatusChange: () -> Void

    /// Church-tax flag of the picked member (shared default when the
    /// member has no own value) — the tax tables differ by kyrka, so
    /// the fetch must follow the member, not a global toggle.
    private var effectiveKyrka: Bool {
        settings.kyrka(forMemberID: householdStore.selectedMember?.id)
    }

    init(settings: CalcSettings, onApiStatusChange: @escaping () -> Void = {}) {
        self.settings = settings
        self.onApiStatusChange = onApiStatusChange
        // Paint instantly from the disk cache; `.task` fetches only missing data.
        _skattekolumner = State(initialValue: Skatt.cachedKolumner(kommun: settings.kommun, kyrka: settings.kyrka(forMemberID: HouseholdStore.shared.selectedMember?.id), år: settings.år))
    }

    var body: some View {
        // Observe the shared settings so changing kommun in Settings re-runs
        // the tax-table task instead of leaving the old empty result visible.
        @Bindable var settings = settings

        // Scrollable: the summary, amounts, ruler and pension card
        // overflow the screen on smaller devices. Without a ScrollView
        // the stack was laid out with an unbounded width proposal, so
        // long footnote texts stayed on one line and got clipped, and
        // the bottom overflowed under the tab bar.
        ScrollView {
            if !settings.kommun.isEmpty,
               skattekolumner == nil,
               !ReferenceDataSharing.allowsReferenceDataRequests {
                Text(EconomyLocale.isSwedish
                     ? "Aktivera delning av kommun och år för att hämta skattdata. Lön kan bara använda sparad data när delning är avstängd."
                     : "Enable sharing municipality and year to fetch tax data. Salary can only use saved data while sharing is off.")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 16)
            }
            if kolumnerPossibleStale {
                Text(EconomyLocale.isSwedish
                     ? "Skattdata kan vara föråldrade. Rensa skattcachen i Inställningar."
                     : "Cached tax data may be stale. Clear the tax cache in Settings.")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 16)
            }
            SalaryInput2(settings: settings, skattekolumner: skattekolumner)
                .frame(maxWidth: .infinity, alignment: .top)
                .padding(.top, 12)
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: "\(settings.kommun)-\(effectiveKyrka)-\(settings.år)-\(householdStore.selectedMemberID?.uuidString ?? "none")-\(settings.taxCacheRevision)") {
            await refetchKolumner()
        }
    }

    private func refetchKolumner() async {
        let kommunInput = settings.kommun
        let kommun = kommunInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let memberID = householdStore.selectedMemberID
        let kyrka = settings.kyrka(forMemberID: memberID)
        let year = settings.år
        guard !kommun.isEmpty else {
            skattekolumner = nil
            kolumnerPossibleStale = false
            return
        }
        defer { onApiStatusChange() }
        // Do not leave a row belonging to a previous municipality/member/year
        // visible while this request is in flight.
        skattekolumner = Skatt.cachedKolumner(kommun: kommun, kyrka: kyrka, år: year)
        kolumnerPossibleStale = false
        do {
            let (tabellnr, _, _, _, _) = try await skatteverket.getSkattetabell(
                kommun: kommun, kyrka: kyrka, år: year)
            guard !Task.isCancelled,
                  settings.kommun == kommunInput,
                  settings.kyrka(forMemberID: memberID) == kyrka, settings.år == year,
                  householdStore.selectedMemberID == memberID else { return }
            guard tabellnr > 0 else {
                throw PublicAPIError.invalidResponse("Missing tax table")
            }
            let row = try await skatteverket.getSkattekolumner(tabell: tabellnr, år: year)
            guard !Task.isCancelled,
                  settings.kommun == kommunInput,
                  settings.kyrka(forMemberID: memberID) == kyrka, settings.år == year,
                  householdStore.selectedMemberID == memberID else { return }
            skattekolumner = row
            kolumnerPossibleStale = false
        } catch {
            guard !Task.isCancelled,
                  settings.kommun == kommunInput,
                  settings.kyrka(forMemberID: memberID) == kyrka, settings.år == year,
                  householdStore.selectedMemberID == memberID else { return }
            // Use only the cache for the captured settings. A failed refresh
            // must not turn valid data into zero or show an unrelated old row.
            skattekolumner = Skatt.cachedKolumner(kommun: kommun, kyrka: kyrka, år: year)
            kolumnerPossibleStale = skattekolumner != nil
        }
    }
}

struct NewContentView_Previews: PreviewProvider {
    static var previews: some View {
        NewContentView(settings: CalcSettings())
    }
}

#endif