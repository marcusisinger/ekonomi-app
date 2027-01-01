#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

struct HouseholdSettingsView: View {
    @ObservedObject private var householdStore = HouseholdStore.shared
    @ObservedObject private var store = StoreManager.shared
    @State private var newMemberName = ""
    @State private var newHouseholdName = ""
    @State private var copyCurrentDataToNewHousehold = false
    @State private var showDeleteHouseholdConfirmation = false
    @State private var householdError: String? = nil
    @State private var showPaywall = false

    var body: some View {
        List {
            Section {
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
                .accessibilityIdentifier("household.deleteButton")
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
        }
        .navigationTitle(EconomyLocale.isSwedish ? "Hushåll" : "Household")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPaywall) { PaywallView() }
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
        if copy, let sourceID, sourceID != household.id {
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
}
#endif
