#if canImport(SwiftUI)
import SwiftUI
import SalaryFeature
import EconomyKit

/// Global settings screen, its own tab in the bottom tab bar.
/// Holds the user-configurable parameters that used to live inside the Lön tab
/// (CalcSettings). API connectivity status lives under Lön & skatt.
struct SettingsView: View {
    @StateObject private var economy = EconomyStoreModel()
    @AppStorage("languageCode") private var languageCode = EconomyLocale.isSwedish ? "sv" : "en"
    @Bindable private var settings = CalcSettings.shared
    @ObservedObject private var householdStore = HouseholdStore.shared
    @ObservedObject private var store = StoreManager.shared
    @ObservedObject private var iconSwitcher = AppIconSwitcher.shared
    @State private var showPaywall = false
    @State private var showPrivacy = false
    @State private var showSupport = false
    @State private var showEULA = false
    @AppStorage(ReferenceDataSharing.storageKey) private var referenceDataSharing = ReferenceDataSharing.undecided.rawValue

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
            Section {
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
                NavigationLink(destination: HouseholdSettingsView()) {
                    HStack {
                        Text(EconomyLocale.isSwedish ? "Hushåll" : "Household")
                        Spacer()
                        Text(householdSubtitle)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .accessibilityIdentifier("settings.householdRow")
                NavigationLink(destination: TaxSettingsView()) {
                    HStack {
                        Text(EconomyLocale.isSwedish ? "Lön & skatt" : "Salary & tax")
                        Spacer()
                        Text(settings.kommun.isEmpty
                             ? (EconomyLocale.isSwedish ? "Välj kommun" : "Choose municipality")
                             : settings.kommun)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .accessibilityIdentifier("settings.taxRow")
            } header: {
                Text(EconomyLocale.isSwedish ? "Allmänt" : "General")
                    .accessibilityIdentifier("settings.generalSectionHeader")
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
                Toggle(EconomyLocale.isSwedish ? "Avrunda belopp på Hem och Budget" : "Round amounts on Home and Budget",
                       isOn: Binding(
                        get: { EconomyStore.shared.values.roundHomeAmounts },
                        set: { EconomyStore.shared.setRoundHomeAmounts($0) }
                       ))
                    .accessibilityIdentifier("settings.roundHomeAmounts")
                Text(EconomyLocale.isSwedish
                     ? "Belopp avrundas till närmaste 10 kr under 50 kr, närmaste 50 kr för 50–999 kr, närmaste 500 kr för 1 000–9 999 kr och närmaste 1 000 kr för 10 000 kr+."
                     : "Amounts round to the nearest 10 kr below 50 kr, nearest 50 kr for 50–999 kr, nearest 500 kr for 1,000–9,999 kr, and nearest 1,000 kr for 10,000 kr+.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("settings.roundingExplanation")
                Toggle(EconomyLocale.isSwedish ? "Förkorta tusental på Hem" : "Abbreviate thousands on Home",
                       isOn: Binding(
                        get: { EconomyStore.shared.values.abbreviateHomeAmounts },
                        set: { EconomyStore.shared.setAbbreviateHomeAmounts($0) }
                       ))
                    .accessibilityIdentifier("settings.abbreviateHomeAmounts")
                Text(EconomyLocale.isSwedish
                     ? "Exempel: 1 000 kr visas som 1 tkr. Engelska: 1k kr."
                     : "Example: 1,000 kr is shown as 1k kr.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                NavigationLink(destination: AppIconPickerView()) {
                    HStack(spacing: 6) {
                        Text(EconomyLocale.isSwedish ? "App-ikon" : "App icon")
                        Spacer()
                        if !store.isPro {
                            Image(systemName: "lock.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Text(currentAppIconStyle.displayName)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .accessibilityIdentifier("settings.appIconRow")
            } header: {
                Text(EconomyLocale.isSwedish ? "Visning" : "Display")
                    .accessibilityIdentifier("settings.displaySectionHeader")
            }
            Section {
                Button(EconomyLocale.isSwedish ? "Visa introduktionen igen" : "Show the tour again") {
                    UserDefaults.standard.set(false, forKey: "hasShownOnboarding")
                }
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
            } header: {
                Text(EconomyLocale.isSwedish ? "Om appen" : "About")
            }
            Section {
                Button(EconomyLocale.isSwedish ? "Integritetspolicy" : "Privacy policy") {
                    showPrivacy = true
                }
                .accessibilityIdentifier("settings.privacyPolicy")
                Button(EconomyLocale.isSwedish ? "Support" : "Support") {
                    showSupport = true
                }
                .accessibilityIdentifier("settings.support")
                Button(EconomyLocale.isSwedish ? "Användarvillkor" : "Terms of use") {
                    showEULA = true
                }
                .accessibilityIdentifier("settings.eula")
                Toggle(EconomyLocale.isSwedish
                       ? "Dela kommun och år med offentliga API:er"
                       : "Share municipality and year with public APIs",
                       isOn: Binding(
                        get: { referenceDataSharing == ReferenceDataSharing.allowed.rawValue },
                        set: { allowed in
                            referenceDataSharing = allowed
                                ? ReferenceDataSharing.allowed.rawValue
                                : ReferenceDataSharing.declined.rawValue
                        }
                       ))
                    .accessibilityIdentifier("settings.referenceDataSharing")
                Text(EconomyLocale.isSwedish
                     ? "Används endast för att hämta skattetabeller. Dina ekonomiska uppgifter stannar på enheten."
                     : "Only used to fetch tax tables. Your household financial data stays on this device.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text(EconomyLocale.isSwedish ? "Support och integritet" : "Support & privacy")
            }
        }
        .navigationTitle(EconomyLocale.isSwedish ? "Inställningar" : "Settings")
        .navSubtitle(householdSubtitle)
        // Sheet on the root view, not on a Section: a Section-hosted sheet
        // dismisses itself when @ObservedObject updates re-render the List.
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .fullScreenCover(isPresented: $showPrivacy) {
            SafariView(url: URL(string: "https://marcusisinger.github.io/ekonomi-app/")!)
        }
        .fullScreenCover(isPresented: $showSupport) {
            SafariView(url: URL(string: "https://marcusisinger.github.io/ekonomi-app/support/")!)
        }
        .fullScreenCover(isPresented: $showEULA) {
            SafariView(url: URL(string: "https://marcusisinger.github.io/ekonomi-app/support/#terms")!)
        }
    }

}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack { SettingsView() }
    }
}
#endif