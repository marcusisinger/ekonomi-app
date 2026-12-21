#if canImport(SwiftUI)
import SwiftUI
import SalaryFeature
import EconomyKit

/// Global settings screen, its own tab in the bottom tab bar.
/// Holds the user-configurable parameters that used to live inside the Lön tab
/// (CalcSettings) plus connectivity status for the external APIs the app uses.
struct SettingsView: View {
    @Bindable private var settings = CalcSettings.shared
    @ObservedObject private var householdStore = HouseholdStore.shared
    @ObservedObject private var store = StoreManager.shared
    @State private var showPaywall = false
    @State private var newMemberName = ""
    @State private var newHouseholdName = ""
    @State private var testing: Set<String> = []
    // Tax-table info for the selected kommun (moved here from the old SkatteView).
    @State private var tabellnr: Int? = nil
    @State private var totalSats: Double = 0
    @State private var taxFootnote: String = ""
    private let skatteverket = Skatt()

    // Public data APIs only — the app is not affiliated with any of them.
    // The ids stay the same internally; only the user-facing names are neutral.
    private let endpoints: [(id: String, name: String, url: String)] = [
        (ApiStatus.skatteverket, "Public API — skattetabeller", "https://skatteverket.entryscape.net"),
        (ApiStatus.scb, "Public API — prisbasbelopp m.m.", "https://api.scb.se"),
        (ApiStatus.riksbank, "Public API — referensränta", "https://api.riksbank.se"),
    ]

    private var currentYear: Int {
        Calendar.current.component(.year, from: Date())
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
                #if DEBUG
                Toggle(EconomyLocale.isSwedish ? "Debug: Pro" : "Debug: Pro", isOn: Binding(
                    get: { store.debugPro },
                    set: { store.debugPro = $0 }))
                #endif
            }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            Section {
                // Header/footer use labeled closures: Section(title) { } footer: is not valid.
                Picker("Hushåll", selection: Binding(
                    get: { householdStore.selectedHouseholdID },
                    set: { householdStore.selectHousehold(id: $0) })) {
                    ForEach(householdStore.households) { household in
                        Text(household.name.isEmpty ? "(unnamed)" : household.name).tag(household.id as UUID?)
                    }
                }
                HStack {
                    TextField("Nytt hushåll", text: $newHouseholdName)
                        .onSubmit(addHousehold)
                    Button("Lägg till", action: addHousehold)
                        .disabled(newHouseholdName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                Button("Ta bort hushåll", role: .destructive) {
                    if let id = householdStore.selectedHouseholdID {
                        householdStore.removeHousehold(id: id)
                    }
                }
                .disabled(householdStore.households.count <= 1)
                TextField("Hushållsnamn", text: Binding(
                    get: { householdStore.household.name },
                    set: { householdStore.renameHousehold(to: $0) }))
                ForEach(householdStore.household.members) { member in
                    HStack {
                        TextField("Namn", text: Binding(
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
                    TextField("Ny medlem", text: $newMemberName)
                        .onSubmit(addMember)
                    Button("Lägg till", action: addMember)
                        .disabled(newMemberName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } header: {
                Text("Hushåll")
            } footer: {
                Text("Välj hushåll för att se dess medlemmar. Medlemmarna används i Lön och Föräldrapenning, så belopp kan länkas till en person. Sparas på enheten.")
            }

            Section("Lön & skatt") {
                Picker("Kommun", selection: $settings.kommun) {
                    Text("Välj kommun").tag("")
                    ForEach(CalcSettings.kommunlista(), id: \.self) { opt in
                        Text(opt).tag(opt)
                    }
                }
                if let tabellnr {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Total skattesats")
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
                    Text("Kolumn:").bold().frame(width: 75, alignment: .leading)
                    Picker("Kolumn", selection: $settings.kolumn) {
                        ForEach(1...6, id: \.self) { k in
                            Text("\(k)").tag(k)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                HStack(spacing: 8) {
                    Toggle("Kyrkoavgift", isOn: $settings.kyrka)
                    InfoButton(title: "Kyrkoavgift", text: "Om du betalar kyrkoavgift ingår den i skattetabellen. Kyrkoavgiften dras direkt från lönen, så nettolönen blir lägre än utan den.")
                }
                HStack(spacing: 8) {
                    Toggle("Föräldralön (10%)", isOn: $settings.fack)
                    InfoButton(title: "Föräldralön (10%)", text: "Slå på detta om arbetsgivaren betalar 10 % extra i form av föräldralön utöver föräldrapenningen från F-kassan.")
                }
                // Plain interpolation: a year must not be thousand-grouped ("2 026").
                Stepper("Inkomstår: \(String(format: "%d", settings.år))", value: $settings.år, in: 2000...currentYear + 1)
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
                        Button("Testa") {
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
                Text("Anslutningar")
            } footer: {
                Text("Appen hämtar skattesatser, prisbasbelopp och referensränta från dessa offentliga API:er. Vi är inte anslutna till någon av dem. Status uppdateras vid varje anrop.")
            }
        }
        .navigationTitle("Inställningar")
        .task(id: "\(settings.kommun)-\(settings.kyrka)-\(settings.år)") {
            await refetchTax()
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
        householdStore.addHousehold(named: name)
        newHouseholdName = ""
    }

    private func refetchTax() async {
        guard !settings.kommun.isEmpty else { tabellnr = nil; return }
        do {
            let (tab, sats, komm, lant, _) = try await skatteverket.getSkattetabell(
                kommun: settings.kommun, kyrka: settings.kyrka, år: settings.år)
            guard tab > 0 else { tabellnr = nil; return }
            tabellnr = tab
            totalSats = settings.kyrka ? sats : komm + lant
            let kyrko = max(0, sats - komm - lant)
            taxFootnote = settings.kyrka
                ? "Kommunal \(String(format: "%.1f", komm)) %  ·  Landsting \(String(format: "%.1f", lant)) %  ·  Kyrka \(String(format: "%.1f", kyrko)) %"
                : "Kommunal \(String(format: "%.1f", komm)) %  ·  Landsting \(String(format: "%.1f", lant)) % (exkl. kyrkoavgift)"
        } catch {
            tabellnr = nil
        }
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
            Text("Senast hämtad " + last.formatted(.relative(presentation: .named)))
        } else {
            Text("Aldrig hämtad")
        }
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack { SettingsView() }
    }
}
#endif