#if canImport(SwiftUI)
import SwiftUI
import SalaryFeature
import EconomyKit

struct TaxSettingsView: View {
    @Bindable private var settings = CalcSettings.shared
    @ObservedObject private var householdStore = HouseholdStore.shared

    // Tax-table info for the selected kommun (moved here from the old SkatteView).
    @State private var tabellnr: Int? = nil
    @State private var totalSats: Double = 0
    @State private var taxFootnote: String = ""
    @State private var taxError: String? = nil
    @State private var taxDataPossibleStale = false
    @State private var showCacheClearNotice = false
    @State private var showCacheClearedNotice = false
    @State private var clearedTableCount = 0
    @State private var cachedTableCount = Skatt.cachedTableCount()
    private let skatteverket = Skatt()

    private var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    private var effectiveKyrka: Bool {
        settings.kyrka(forMemberID: householdStore.selectedMember?.id)
    }

    private var kyrkaBinding: Binding<Bool> {
        Binding(
            get: { settings.kyrka(forMemberID: self.householdStore.selectedMember?.id) },
            set: { settings.setKyrka($0, forMemberID: self.householdStore.selectedMember?.id) }
        )
    }

    var body: some View {
        List {
            Section(EconomyLocale.isSwedish ? "Lön & skatt" : "Salary & tax") {
                Picker(EconomyLocale.isSwedish ? "Kommun" : "Municipality", selection: $settings.kommun) {
                    Text(EconomyLocale.isSwedish ? "Välj kommun" : "Choose municipality").tag("")
                    ForEach(CalcSettings.kommunlista(), id: \.self) { opt in
                        Text(opt).tag(opt)
                    }
                }
                if let taxError {
                    Text(taxError).foregroundStyle(.red)
                }
                if taxDataPossibleStale {
                    Text(EconomyLocale.isSwedish
                         ? "Sparad skattdata kan vara föråldrad. Rensa cachen och hämta igen."
                         : "Cached tax data may be stale. Clear the cache to fetch it again.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                if tabellnr != nil {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(EconomyLocale.isSwedish ? "Total skattesats" : "Total tax rate")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(String(format: "%.1f %%", totalSats))
                                .font(.title2).bold()
                        }
                        Text(taxFootnote)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
                HStack {
                    Text(EconomyLocale.isSwedish ? "Kolumn:" : "Column:").bold().frame(width: 75, alignment: .leading)
                    Picker(EconomyLocale.isSwedish ? "Kolumn" : "Column", selection: $settings.kolumn) {
                        ForEach(1...6, id: \.self) { k in
                            Text("\(k)").tag(k)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                HStack(spacing: 8) {
                    Toggle(EconomyLocale.isSwedish ? "Kyrkoavgift" : "Church tax", isOn: kyrkaBinding)
                    InfoButton(title: EconomyLocale.isSwedish ? "Kyrkoavgift" : "Church tax",
                               text: EconomyLocale.isSwedish
                                   ? "Om du betalar kyrkoavgift ingår den i skattetabellen. Kyrkoavgiften dras direkt från lönen, så nettolönen blir lägre än utan den."
                                   : "If you pay church tax it is included in the tax table. Church tax is deducted directly from your salary, so net pay is lower than without it.")
                }
                Toggle(EconomyLocale.isSwedish ? "Dölj SGI-varning i föräldrapenning" : "Hide SGI warning in parental leave",
                       isOn: $settings.hideSgiWarning)
                    .accessibilityIdentifier("settings.hideSgiWarning")
                Text(EconomyLocale.isSwedish
                     ? "Döljer varningen om att föräldrapenningen räknas på heltidslön (SGI) när deltid är aktiverat. Själva beräkningen ändras inte."
                     : "Hides the warning that parental leave is calculated on full-time salary (SGI) when part-time is enabled. The calculation itself is unchanged.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                // Föräldralön (fack) lives only on the Föräldrapenning tab —
                // one place for one flag, per member via CalcSettings.
                // Plain interpolation: a year must not be thousand-grouped ("2 026").
                Stepper(EconomyLocale.isSwedish ? "Inkomstår: \(String(format: "%d", settings.år))" : "Income year: \(String(format: "%d", settings.år))", value: $settings.år, in: 2000...currentYear + 1)
                Button(EconomyLocale.isSwedish
                       ? "Rensa cache (\(cachedTableCount))"
                       : "Clear cache (\(cachedTableCount))") {
                    if ReferenceDataSharing.allowsReferenceDataRequests {
                        clearedTableCount = Skatt.cachedTableCount()
                        _ = Skatt.clearCache()
                        cachedTableCount = Skatt.cachedTableCount()
                        settings.taxCacheRevision += 1
                        showCacheClearedNotice = true
                    } else {
                        showCacheClearNotice = true
                    }
                }
                .accessibilityIdentifier("settings.clearTaxCache")
                Text(EconomyLocale.isSwedish
                     ? "Antal cachade skatt-tabeller som tas bort: \(cachedTableCount). De hämtas igen."
                     : "Cached tax tables to remove: \(cachedTableCount). They are fetched again.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("settings.clearTaxCacheCount")
                NavigationLink(destination: ApiSettingsView()) {
                    HStack {
                        Text(EconomyLocale.isSwedish ? "API:er" : "APIs")
                        Spacer()
                        Text("\(ApiCatalog.endpoints.count)")
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityIdentifier("settings.apiRow")
            }
        }
        .alert(
            EconomyLocale.isSwedish ? "Aktivera delning för att hämta skattdata" : "Enable sharing to fetch tax data",
            isPresented: $showCacheClearNotice
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(EconomyLocale.isSwedish
                 ? "Lön och föräldrapenning kan bara använda sparad data när delning är avstängd. Aktivera delning av kommun och år för att rensa cachen och hämta nya tabeller."
                 : "Salary and parental benefit can only use saved data while sharing is off. Enable sharing municipality and year to clear the cache and fetch new tables.")
        }
        .alert(
            EconomyLocale.isSwedish ? "Rensa cache" : "Clear cache",
            isPresented: $showCacheClearedNotice
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(clearedTableCount == 0
                 ? (EconomyLocale.isSwedish
                    ? "Inga cachade skatt-tabeller hittades."
                    : "No cached tax tables were found.")
                 : (EconomyLocale.isSwedish
                    ? "Antal rensade skatt-tabeller: \(clearedTableCount). De hämtas igen."
                    : "Cached tax tables removed: \(clearedTableCount). They will be fetched again."))
                .accessibilityIdentifier("settings.clearTaxCacheResult")
        }
        .navigationTitle(EconomyLocale.isSwedish ? "Lön & skatt" : "Salary & tax")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            cachedTableCount = Skatt.cachedTableCount()
        }
        .task(id: "\(settings.kommun)-\(effectiveKyrka)-\(settings.år)-\(householdStore.selectedMemberID?.uuidString ?? "none")-\(settings.taxCacheRevision)") {
            await refetchTax()
            guard !Task.isCancelled else { return }
            cachedTableCount = Skatt.cachedTableCount()
        }
    }

    private func refetchTax() async {
        let kommunInput = settings.kommun
        let kommun = kommunInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let memberID = householdStore.selectedMemberID
        let kyrka = settings.kyrka(forMemberID: memberID)
        let year = settings.år
        guard !kommun.isEmpty else {
            tabellnr = nil
            totalSats = 0
            taxFootnote = ""
            taxError = nil
            taxDataPossibleStale = false
            return
        }
        do {
            let (tab, sats, komm, lant, _) = try await skatteverket.getSkattetabell(
                kommun: kommun, kyrka: kyrka, år: year)
            guard !Task.isCancelled,
                  settings.kommun == kommunInput,
                  settings.kyrka(forMemberID: memberID) == kyrka, settings.år == year,
                  householdStore.selectedMemberID == memberID else { return }
            guard tab > 0 else {
                throw PublicAPIError.invalidResponse("Missing tax table")
            }
            applyTaxTable(tab: tab, sats: sats, komm: komm, lant: lant, kyrka: kyrka)
            taxError = nil
            taxDataPossibleStale = false
        } catch {
            guard !Task.isCancelled,
                  settings.kommun == kommunInput,
                  settings.kyrka(forMemberID: memberID) == kyrka, settings.år == year,
                  householdStore.selectedMemberID == memberID else { return }
            if let cached = Skatt.cachedTabell(kommun: kommun, kyrka: kyrka, år: year) {
                applyTaxTable(tab: cached.0, sats: cached.1, komm: cached.2,
                              lant: cached.3, kyrka: kyrka)
                taxDataPossibleStale = true
            } else {
                tabellnr = nil
                totalSats = 0
                taxFootnote = ""
                taxDataPossibleStale = false
            }
            taxError = EconomyLocale.isSwedish
                ? "Skattdata kunde inte hämtas. Sparad data visas om den finns."
                : "Tax data could not be fetched. Cached data is shown if available."
        }
    }

    private func applyTaxTable(tab: Int, sats: Double, komm: Double, lant: Double, kyrka: Bool) {
        tabellnr = tab
        totalSats = kyrka ? sats : komm + lant
        let kyrko = max(0, sats - komm - lant)
        taxFootnote = kyrka
            ? (EconomyLocale.isSwedish
                ? "Kommunal \(String(format: "%.1f", komm)) %  ·  Landsting \(String(format: "%.1f", lant)) %  ·  Kyrka \(String(format: "%.1f", kyrko)) %"
                : "Municipal \(String(format: "%.1f", komm)) %  ·  County \(String(format: "%.1f", lant)) %  ·  Church \(String(format: "%.1f", kyrko)) %")
            : (EconomyLocale.isSwedish
                ? "Kommunal \(String(format: "%.1f", komm)) %  ·  Landsting \(String(format: "%.1f", lant)) % (exkl. kyrkoavgift)"
                : "Municipal \(String(format: "%.1f", komm)) %  ·  County \(String(format: "%.1f", lant)) % (excl. church tax)")
    }
}
#endif
