#if canImport(SwiftUI)
import SwiftUI
import SalaryFeature
import EconomyKit

/// Global settings screen, its own tab in the bottom tab bar.
/// Holds the user-configurable parameters that used to live inside the Lön tab
/// (CalcSettings) plus connectivity status for the external APIs the app uses.
struct SettingsView: View {
    @StateObject private var economy = EconomyStoreModel()
    @AppStorage("languageCode") private var languageCode = EconomyLocale.isSwedish ? "sv" : "en"
    @Bindable private var settings = CalcSettings.shared
    @ObservedObject private var householdStore = HouseholdStore.shared
    @ObservedObject private var store = StoreManager.shared
    @ObservedObject private var iconSwitcher = AppIconSwitcher.shared
    @State private var showPaywall = false
    @State private var newMemberName = ""
    @State private var newHouseholdName = ""
    @State private var copyCurrentDataToNewHousehold = false
    @State private var showDeleteHouseholdConfirmation = false
    @State private var householdError: String? = nil
    @State private var testing: Set<String> = []
    // Tax-table info for the selected kommun (moved here from the old SkatteView).
    @State private var tabellnr: Int? = nil
    @State private var totalSats: Double = 0
    @State private var taxFootnote: String = ""
    @State private var taxError: String? = nil
    @State private var taxDataPossibleStale = false
    private let skatteverket = Skatt()

    // Public data APIs only — the app is not affiliated with any of them.
    // The ids stay the same internally; only the user-facing names are neutral.
    private let endpoints: [(id: String, name: String, url: String)] = [
        (ApiStatus.skatteverket, "Public API — skattetabeller", "https://skatteverket.entryscape.net"),
        (ApiStatus.scb, "Public API — prisbasbelopp m.m.", "https://api.scb.se"),
        (ApiStatus.riksbank, "Public API — referensränta", "https://api.riksbank.se"),
    ]

    private var householdSubtitle: String {
        let name = householdStore.household.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty
            ? (EconomyLocale.isSwedish ? "Hushåll" : "Household") : name
    }

    private var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    /// Church-tax flag of the picked member (shared default when the
    /// member has no own value) — the tax rate shown here follows it.
    private var effectiveKyrka: Bool {
        settings.kyrka(forMemberID: householdStore.selectedMember?.id)
    }

    /// Per-member church-tax toggle: edits the picked member's own
    /// flag, or the shared default when no member is picked.
    private var kyrkaBinding: Binding<Bool> {
        Binding(
            get: { settings.kyrka(forMemberID: self.householdStore.selectedMember?.id) },
            set: { settings.setKyrka($0, forMemberID: self.householdStore.selectedMember?.id) }
        )
    }

    var body: some View {
        List {
            Section(EconomyLocale.isSwedish ? "Pro" : "Pro") {
                if store.hasPurchased {
                    Label(EconomyLocale.isSwedish ? "Pro aktivt (köpt)" : "Pro active (purchased)", systemImage: "crown.fill")
                } else if store.isTrialActive {
                    Label(EconomyLocale.isSwedish
                           ? "Provperiod: \(store.trialDaysRemaining) dagar kvar"
                           : "Trial: \(store.trialDaysRemaining) days left", systemImage: "clock")
                    Button(EconomyLocale.isSwedish ? "Köp Pro nu" : "Buy Pro now") { showPaywall = true }
                } else {
                    Button(EconomyLocale.isSwedish ? "Lås upp Pro" : "Unlock Pro") { showPaywall = true }
                }
            }
            Section {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 12) {
                    ForEach(AppIconStyle.allCases) { style in
                        appIconButton(style)
                    }
                }
                .padding(.vertical, 4)
                if let errorMessage = iconSwitcher.errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                Text(EconomyLocale.isSwedish
                     ? "Välj typsnitt, färg och motiv. De alternativa stilarna ingår i Pro."
                     : "Choose a font, color, and motif. The alternate styles are included in Pro.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text(EconomyLocale.isSwedish ? "App-ikon" : "App icon")
                    .font(.callout).foregroundColor(.secondary).fontWeight(.bold)
            }
            Section {
                // Header/footer use labeled closures: Section(title) { } footer: is not valid.
                if let householdError {
                    Text(householdError).foregroundStyle(.red)
                }
                Picker(EconomyLocale.isSwedish ? "Hushåll" : "Household", selection: Binding(
                    get: { householdStore.selectedHouseholdID },
                    set: { householdStore.selectHousehold(id: $0) })) {
                    ForEach(householdStore.households) { household in
                        Text(household.name.isEmpty ? "(unnamed)" : household.name).tag(household.id as UUID?)
                    }
                }
                HStack {
                    TextField(EconomyLocale.isSwedish ? "Nytt hushåll" : "New household", text: $newHouseholdName)
                        .onSubmit(addHousehold)
                    Button(EconomyLocale.isSwedish ? "Lägg till" : "Add", action: addHousehold)
                        .disabled(newHouseholdName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                Toggle(EconomyLocale.isSwedish ? "Kopiera budget och lån från nuvarande hushåll" : "Copy budget and loans from the current household", isOn: $copyCurrentDataToNewHousehold)
                Button(EconomyLocale.isSwedish ? "Ta bort hushåll" : "Delete household", role: .destructive) {
                    showDeleteHouseholdConfirmation = true
                }
                .disabled(householdStore.households.count <= 1)
                .confirmationDialog(EconomyLocale.isSwedish ? "Ta bort hushållet?" : "Delete this household?",
                                    isPresented: $showDeleteHouseholdConfirmation, titleVisibility: .visible) {
                    Button(EconomyLocale.isSwedish ? "Ta bort" : "Delete", role: .destructive) {
                        if let id = householdStore.selectedHouseholdID {
                            householdError = nil
                            do {
                                try HouseholdDataFiles.deleteHouseholdData(householdID: id, in: HouseholdDataFiles.documentDirectory)
                                householdStore.removeHousehold(id: id)
                            } catch {
                                householdError = EconomyLocale.isSwedish
                                    ? "Hushållet kunde inte tas bort helt. Hushållet finns kvar."
                                    : "The household could not be deleted completely. The household is still present."
                            }
                        }
                    }
                    Button(EconomyLocale.isSwedish ? "Avbryt" : "Cancel", role: .cancel) {}
                } message: {
                    Text(EconomyLocale.isSwedish
                         ? "Hushållet och dess medlemmar raderas. Det går inte att ångra."
                         : "The household and its members are deleted. This cannot be undone.")
                }
                TextField(EconomyLocale.isSwedish ? "Hushållsnamn" : "Household name", text: Binding(
                    get: { householdStore.household.name },
                    set: { householdStore.renameHousehold(to: $0) }))
                ForEach(householdStore.household.members) { member in
                    HStack {
                        TextField(EconomyLocale.isSwedish ? "Namn" : "Name", text: Binding(
                            get: { member.name },
                            set: { householdStore.renameMember(id: member.id, to: $0) }))
                        Button(role: .destructive) {
                            householdStore.removeMember(id: member.id)
                        } label: {
                            Image(systemName: "person.badge.minus")
                        }
                    }
                }
                HStack {
                    TextField(EconomyLocale.isSwedish ? "Ny medlem" : "New member", text: $newMemberName)
                        .onSubmit(addMember)
                    Button(EconomyLocale.isSwedish ? "Lägg till" : "Add", action: addMember)
                        .disabled(newMemberName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } header: {
                Text(EconomyLocale.isSwedish ? "Hushåll" : "Household")
            } footer: {
                Text(EconomyLocale.isSwedish
                     ? "Välj hushåll för att byta budget och lån — varje hushåll har egna. Medlemmarna används i Lön och Föräldrapenning. Skapa ett nytt hushåll och kopiera nuvarande för att testa scenarier utan att ändra dina riktiga siffror. Sparas på enheten."
                     : "Choose a household to switch its budget and loans — each household has its own. Members are used in Salary and Parental Leave. Create a new household and copy the current one to try scenarios without changing your real numbers. Stored on the device.")
            }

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
                         ? "Sparad skattdata kan vara föråldrad. Rensa skattcachen och hämta igen."
                         : "Cached tax data may be stale. Clear the tax cache to fetch it again.")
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
                Button(EconomyLocale.isSwedish ? "Rensa skattcache" : "Clear tax cache") {
                    Skatt.clearCache()
                    settings.taxCacheRevision += 1
                }
                .accessibilityIdentifier("settings.clearTaxCache")
                Text(EconomyLocale.isSwedish
                     ? "Prova detta om lönedata inte fungerar korrekt. De sparade skatt-tabellerna tas bort och hämtas igen."
                     : "Try this if salary data is not working correctly. The saved tax tables are removed and fetched again.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                ForEach(endpoints, id: \.id) { endpoint in
                    HStack {
                        statusDot(endpoint.id)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(endpoint.name)
                            lastFetchedText(endpoint.id)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(EconomyLocale.isSwedish ? "Testa" : "Test") {
                            testing.insert(endpoint.id)
                            Task {
                                _ = await ApiStatus.probe(endpoint.id, urlString: endpoint.url)
                                testing.remove(endpoint.id)
                            }
                        }
                        .disabled(testing.contains(endpoint.id))
                    }
                }
            } header: {
                Text(EconomyLocale.isSwedish ? "Anslutningar" : "Connections")
            } footer: {
                Text(EconomyLocale.isSwedish
                     ? "Appen hämtar skattesatser, prisbasbelopp och referensränta från dessa offentliga API:er. Vi är inte anslutna till någon av dem. Status uppdateras vid varje anrop."
                     : "The app fetches tax rates, the base amount and the reference rate from these public APIs. We are not affiliated with any of them. Status is updated on every request.")
            }
            Section {
                Toggle(EconomyLocale.isSwedish ? "Visa tips" : "Show tips", isOn: Binding(
                    get: { economy.values.tipsEnabled },
                    set: { economy.setTipsEnabled($0) }
                ))
                    .accessibilityIdentifier("settings.tipsEnabled")
                Text(EconomyLocale.isSwedish
                     ? "Stäng av alla tips i appen. Tips är aktiverade som standard."
                     : "Turn off all tips in the app. Tips are enabled by default.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text(EconomyLocale.isSwedish ? "Tips" : "Tips")
                    .font(.callout).foregroundColor(.secondary).fontWeight(.bold)
            }
            Section {
                Button(EconomyLocale.isSwedish ? "Visa introduktionen igen" : "Show the tour again") {
                    UserDefaults.standard.set(false, forKey: "hasShownOnboarding")
                }
            } header: {
                Text(EconomyLocale.isSwedish ? "Om appen" : "About")
            }
            Section {
                Picker(EconomyLocale.isSwedish ? "Språk" : "Language", selection: Binding(
                    get: { economy.values.languageCode },
                    set: { code in
                        languageCode = code
                        EconomyStore.shared.setLanguage(code)
                    })) {
                    Text("Svenska").tag("sv")
                    Text("English").tag("en")
                }
                Text(EconomyLocale.isSwedish
                     ? "Språket gäller hela appen."
                     : "The language applies to the whole app.")
                    .font(.caption)
            }
        }
        .navigationTitle(EconomyLocale.isSwedish ? "Inställningar" : "Settings")
        .navSubtitle(householdSubtitle)
        .task(id: "\(settings.kommun)-\(effectiveKyrka)-\(settings.år)-\(householdStore.selectedMemberID?.uuidString ?? "none")-\(settings.taxCacheRevision)") {
            await refetchTax()
        }
        // Sheet on the root view, not on a Section: a Section-hosted sheet
        // dismisses itself when @ObservedObject updates re-render the List.
        .sheet(isPresented: $showPaywall) { PaywallView() }
    }

    private func appIconButton(_ style: AppIconStyle) -> some View {
        let locked = style.isProOnly && !store.isPro
        let currentStyle = store.isPro ? iconSwitcher.selectedStyle : AppIconStyle.bookman
        let selected = !locked && currentStyle == style
        return Button {
            if locked {
                showPaywall = true
            } else {
                iconSwitcher.errorMessage = nil
                iconSwitcher.select(style)
            }
        } label: {
            VStack(spacing: 6) {
                ZStack(alignment: .bottomTrailing) {
                    Image(style.previewName)
                        .resizable()
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .opacity(locked ? 0.45 : 1)
                    if locked {
                        Image(systemName: "lock.fill")
                            .font(.caption2)
                            .foregroundStyle(.white)
                            .padding(4)
                            .background(Color.black.opacity(0.45), in: Circle())
                    }
                }
                Text(iconStyleName(style))
                    .font(.caption2)
                    .foregroundStyle(locked ? .secondary : .primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(selected ? Color.accentColor.opacity(0.12) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .disabled(iconSwitcher.isUpdating)
        .accessibilityIdentifier("app-icon-\(style.rawValue)")
        .accessibilityLabel(iconStyleName(style))
    }

    private func iconStyleName(_ style: AppIconStyle) -> String {
        switch style {
        case .bookman: return "Bookman"
        case .lato: return "Lato"
        case .flat: return EconomyLocale.isSwedish ? "Platt" : "Flat"
        case .ocean: return "Ocean"
        case .bill: return EconomyLocale.isSwedish ? "Sed el" : "Bill"
        case .card: return EconomyLocale.isSwedish ? "Kort" : "Card"
        }
    }

    private func addMember() {
        let name = newMemberName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        householdStore.addMember(named: name)
        newMemberName = ""
    }

    private func addHousehold() {
        let name = newHouseholdName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        // Free tier: one household. Additional households are Pro.
        if householdStore.households.count >= 1 && !store.isPro {
            showPaywall = true
            return
        }
        // Copy before adding: addHousehold selects the new one, so the
        // current household id must be captured first.
        let sourceID = householdStore.selectedHouseholdID
        let copy = copyCurrentDataToNewHousehold && sourceID != nil
        householdError = nil
        let household = householdStore.addHousehold(named: name)
        if copy, let sourceID {
            do {
                try HouseholdDataFiles.copyHouseholdData(from: sourceID, to: household.id, in: HouseholdDataFiles.documentDirectory)
            } catch {
                householdError = EconomyLocale.isSwedish
                    ? "Budgeten och lånen kunde inte kopieras. Försök igen."
                    : "The budget and loans could not be copied. Try again."
            }
        }
        newHouseholdName = ""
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

    @ViewBuilder
    private func statusDot(_ id: String) -> some View {
        Circle()
            .fill(dotColor(id))
            .frame(width: 10, height: 10)
    }

    private func dotColor(_ id: String) -> Color {
        if ApiStatus.isOk(id) { return .green }
        if ApiStatus.lastSuccess(id) != nil { return .red }
        return .gray
    }

    @ViewBuilder
    private func lastFetchedText(_ id: String) -> some View {
        if let last = ApiStatus.lastSuccess(id) {
            Text((EconomyLocale.isSwedish ? "Senast hämtad " : "Last fetched ") + last.formatted(.relative(presentation: .named)))
        } else {
            Text(EconomyLocale.isSwedish ? "Aldrig hämtad" : "Never fetched")
        }
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack { SettingsView() }
    }
}
#endif