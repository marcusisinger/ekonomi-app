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
    @State private var testing: Set<String> = []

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
            ? (EconomyLocale.isSwedish ? "Välj hushåll" : "Choose household") : name
    }

    private var currentAppIconStyle: AppIconStyle {
        store.isPro ? iconSwitcher.selectedStyle : .bookman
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
                NavigationLink(destination: HouseholdSettingsView()) {
                    HStack(spacing: 12) {
                        Image(systemName: "house.fill")
                            .font(.title2)
                            .foregroundStyle(.blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(EconomyLocale.isSwedish ? "Hushåll" : "Household")
                            Text(householdSubtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 6)
                }
                .accessibilityIdentifier("settings.householdRow")
            }

            Section {
                NavigationLink(destination: TaxSettingsView()) {
                    HStack(spacing: 12) {
                        Image(systemName: "percent")
                            .font(.title2)
                            .foregroundStyle(.blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(EconomyLocale.isSwedish ? "Lön & skatt" : "Salary & tax")
                            Text(settings.kommun.isEmpty
                                 ? (EconomyLocale.isSwedish ? "Välj kommun" : "Choose municipality")
                                 : settings.kommun)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 6)
                }
                .accessibilityIdentifier("settings.taxRow")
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
                NavigationLink(destination: AppIconPickerView()) {
                    HStack(spacing: 12) {
                        Image(currentAppIconStyle.previewName)
                            .resizable()
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 11))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(EconomyLocale.isSwedish ? "App-ikon" : "App icon")
                            Text(currentAppIconStyle.displayName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if !store.isPro {
                            Image(systemName: "lock.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .accessibilityIdentifier("settings.appIconRow")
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
        // Sheet on the root view, not on a Section: a Section-hosted sheet
        // dismisses itself when @ObservedObject updates re-render the List.
        .sheet(isPresented: $showPaywall) { PaywallView() }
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