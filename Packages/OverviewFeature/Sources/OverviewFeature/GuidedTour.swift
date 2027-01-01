#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import SalaryFeature
#if os(iOS)
import SafariServices
#elseif os(macOS)
import AppKit
#endif

#if os(iOS)
private struct TourSafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
#endif

/// One step of the guided tour: a tab, what it does, and how to get there.
private struct TourStep {
    let tab: EconomyTab?
    let systemImage: String
    let title: String
    let body: String
}


/// First-launch guided tour, shown once at app entry over the Hem tab.
/// Replaces the two-step SalaryFeature onboarding and the SkuldfriFeature
/// onboarding. Finishing (or skipping) marks `hasShownOnboarding`, and
/// Settings can show it again.
public struct GuidedTour: View {
    @AppStorage("hasShownOnboarding") private var hasShownOnboarding = false
    @AppStorage(EconomyKit.ReferenceDataSharing.storageKey) private var sharingChoice = EconomyKit.ReferenceDataSharing.undecided.rawValue
    @Bindable private var settings = CalcSettings.shared
    @ObservedObject private var householdStore = HouseholdStore.shared
    @State private var sharingAllowed = ReferenceDataSharing.current == .allowed
    @State private var showPrivacy = false
    @State private var showSharingWarning = false
    @State private var stepIndex = 0
    @StateObject private var economy = EconomyStoreModel()

    public init() {}

    private var swedish: Bool { economy.values.languageCode == "sv" }

    private var steps: [TourStep] {
        let sv = swedish
        return [
            TourStep(tab: .overview, systemImage: "house",
                     title: sv ? "Hem" : "Home",
                     body: sv
                         ? "Din startskärm. Här ser du den här månadens prognos och en snabb överblick över hushållet — inkomster, utgifter, lån och skulder samlade på ett ställe."
                         : "Your start screen. See this month's projection and a quick household overview — income, expenses, loans and debt — all in one place."),
            TourStep(tab: .salary, systemImage: "banknote",
                     title: sv ? "Inkomst" : "Income",
                     body: sv
                         ? "Räkna ut lön efter skatt och planera föräldrapenning i kalendern. Lägg till belopp som frysta värden i Budgeten så påverkas inte budgeten om lönen ändras senare."
                         : "Calculate pay after tax and plan parental leave in the calendar. Add amounts to Budget as frozen snapshots, so a later salary change does not silently move your budget."),
            TourStep(tab: .budget, systemImage: "chart.pie",
                     title: "Budget",
                     body: sv
                         ? "Hushållsbudgeten med kategorier och poster. Du kan flytta poster mellan kategorier, sortera dem manuellt och se månadens prognos på Hem-fliken."
                         : "The household budget with categories and rows. Move rows between categories, sort them manually, and see the monthly projection on the Home tab."),
            TourStep(tab: .skuldfri, systemImage: "checkmark.seal",
                     title: sv ? "Lån" : "Loans",
                     body: sv
                         ? "Räkna på lån med amortering och ränta, se när skulden är borta — och få förslag på extra amortering när budgeten har ett överskott."
                         : "Work on loans with amortization and interest, see when the debt is gone — and get suggestions for extra amortization when the budget has a surplus."),
            TourStep(tab: nil, systemImage: "gearshape",
                     title: sv ? "Kom igång" : "Get started",
                     body: sv
                         ? "Välj kommun för skatteräkningen och ge hushållet ett namn."
                         : "Choose a municipality for tax calculations and give your household a name."),
        ]
    }

    private var step: TourStep { steps[stepIndex] }
    private var isLast: Bool { stepIndex == steps.count - 1 }
    private var isIncomeStep: Bool { step.tab == .salary }
    private var privacyURL: URL {
        URL(string: "https://marcusisinger.github.io/ekonomi-app/")!
    }

    private func setupField(icon: String, title: String, content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                )
        }
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()
                Image(systemName: step.systemImage)
                    .font(.system(size: 56))
                    .foregroundStyle(.tint)
                    .padding()
                    .background(Circle().fill(Color(.secondarySystemFill)))
                Text(step.title)
                    .font(.largeTitle.bold())
                    .accessibilityIdentifier("tour.step.\(stepIndex)")
                Text(step.body)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .fixedSize(horizontal: false, vertical: true)

                if isIncomeStep {
                    VStack(spacing: 16) {
                        Text(swedish
                             ? "Skicka kommun och år till Skatteverket och SCB för att hämta offentliga skattetabeller. Dina ekonomiska uppgifter stannar på enheten."
                             : "Send municipality and year to Skatteverket and SCB to fetch public tax tables. Your household financial data stays on this device.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Toggle(swedish
                               ? "Dela kommun och år"
                               : "Share municipality and year",
                               isOn: $sharingAllowed)
                            .accessibilityIdentifier("tour.sharingToggle")
                            .onChange(of: sharingAllowed) { _, allowed in
                                setSharingChoice(allowed)
                            }
                        if sharingChoice == EconomyKit.ReferenceDataSharing.declined.rawValue {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "exclamationmark.triangle")
                                    .font(.callout)
                                    .foregroundStyle(.orange)
                                Text(swedish
                                     ? "Lön efter skatt fungerar inte korrekt utan skattetabeller. Slå på delningen för att hämta dem."
                                     : "Salary after tax will not be calculated correctly without tax tables. Turn on sharing to fetch them.")
                                    .font(.callout)
                                    .foregroundStyle(.orange)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("tour.sharingWarning")
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Button(swedish ? "Läs integritetspolicyn" : "Read the privacy policy") {
                            #if os(iOS)
                            showPrivacy = true
                            #else
                            NSWorkspace.shared.open(privacyURL)
                            #endif
                        }
                        .accessibilityIdentifier("tour.privacyPolicy")
                    }
                    .padding(.horizontal, 32)
                }

                if isLast {
                    VStack(spacing: 18) {
                        setupField(
                            icon: "location",
                            title: swedish ? "Kommun" : "Municipality"
                        ) {
                            Menu {
                                Picker(selection: $settings.kommun,
                                       label: Text(swedish ? "Kommun" : "Municipality")) {
                                    Text(swedish ? "Välj kommun" : "Choose municipality").tag("")
                                    ForEach(CalcSettings.kommunlista(), id: \.self) { municipality in
                                        Text(municipality).tag(municipality)
                                    }
                                }
                                .pickerStyle(.inline)
                                .labelsHidden()
                            } label: {
                                HStack(spacing: 8) {
                                    Text(settings.kommun.isEmpty
                                         ? (swedish ? "Välj kommun" : "Choose municipality")
                                         : settings.kommun)
                                        .foregroundStyle(settings.kommun.isEmpty ? .secondary : .primary)
                                    Spacer()
                                    Image(systemName: "chevron.up.chevron.down")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .accessibilityIdentifier("tour.municipality")
                        }

                        Divider().opacity(0.15)

                        setupField(
                            icon: "house",
                            title: swedish ? "Hushållsnamn (valfritt)" : "Household name (optional)"
                        ) {
                            TextField(swedish ? "T.ex. Hem" : "e.g. Home",
                                      text: Binding(
                                        get: { householdStore.household.name },
                                        set: { householdStore.renameHousehold(to: $0) }))
                                .textFieldStyle(.plain)
                                .accessibilityIdentifier("tour.householdName")
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(Color.primary.opacity(0.055))
                    )
                    .padding(.horizontal, 24)
                }

                Spacer()

                HStack(spacing: 8) {
                    ForEach(steps.indices, id: \.self) { i in
                        Circle()
                            .fill(Color.primary.opacity(i == stepIndex ? 1 : 0.3))
                            .frame(width: 8, height: 8)
                    }
                }

                HStack {
                    if sharingChoice != EconomyKit.ReferenceDataSharing.undecided.rawValue {
                        Button(swedish ? "Hoppa över" : "Skip") {
                            // Skipping the tour must not silently grant consent.
                            if sharingChoice == EconomyKit.ReferenceDataSharing.undecided.rawValue {
                                setSharingChoice(false)
                            }
                            finish()
                        }
                        .tint(.secondary)
                        .accessibilityIdentifier("tour.skip")
                    }
                    Spacer()
                    if stepIndex > 0 {
                        Button(swedish ? "Tillbaka" : "Back") {
                            stepIndex -= 1
                        }
                    }
                    Button {
                        if isIncomeStep && sharingChoice == EconomyKit.ReferenceDataSharing.undecided.rawValue {
                            showSharingWarning = true
                            return
                        }
                        if isLast { finish() } else { stepIndex += 1 }
                    } label: {
                        Text(isLast ? (swedish ? "Börja" : "Get started") : (swedish ? "Nästa" : "Next"))
                            .accessibilityIdentifier("tour.next")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .navigationTitle(swedish ? "Välkommen till Riksdaler" : "Welcome to Riksdaler")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .principal) { EmptyView() }
            }
            .alert(swedish ? "Välj delning av kommun och år" : "Choose whether to share municipality and year",
                   isPresented: $showSharingWarning) {
                Button(swedish ? "Tillåt delning" : "Allow sharing") {
                    setSharingChoice(true)
                }
                .accessibilityIdentifier("tour.sharingAllow")
                Button(swedish ? "Dela inte" : "Do not share") {
                    setSharingChoice(false)
                }
                .accessibilityIdentifier("tour.sharingDecline")
                Button(swedish ? "Avbryt" : "Cancel", role: .cancel) {}
                .accessibilityIdentifier("tour.sharingWarningCancel")
            } message: {
                Text(swedish
                     ? "Välj om du vill dela kommun och år för att hämta skattetabeller. Dina ekonomiska uppgifter stannar på enheten."
                     : "Choose whether to share municipality and year to fetch tax tables. Your household financial data stays on this device.")
            }
            #if os(iOS)
            .fullScreenCover(isPresented: $showPrivacy) {
                TourSafariView(url: privacyURL)
            }
            #endif
        }
    }

    private func setSharingChoice(_ allowed: Bool) {
        sharingAllowed = allowed
        let choice: EconomyKit.ReferenceDataSharing = allowed ? .allowed : .declined
        sharingChoice = choice.rawValue
        EconomyKit.ReferenceDataSharing.set(choice)
    }

    private func finish() {
        // A missing choice must never silently grant consent.
        if sharingChoice == EconomyKit.ReferenceDataSharing.undecided.rawValue {
            setSharingChoice(false)
        }
        hasShownOnboarding = true
    }
}
#endif
