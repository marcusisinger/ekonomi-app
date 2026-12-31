#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
#if os(iOS)
import SafariServices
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
/// onboarding. Each step can jump straight to its tab; finishing (or
/// skipping) marks `hasShownOnboarding`, and Settings can show it again.
public struct GuidedTour: View {
    @AppStorage("hasShownOnboarding") private var hasShownOnboarding = false
    @AppStorage(EconomyKit.ReferenceDataSharing.storageKey) private var sharingChoice = EconomyKit.ReferenceDataSharing.undecided.rawValue
    @State private var showPrivacy = false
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
                     title: sv ? "Inställningar" : "Settings",
                     body: sv
                         ? "Välj kommun och kyrkoavgift för skatteräkningen, hantera hushåll och se var taxetabeller hämtas från. Appen gör anrop till offentliga API:er och behöver internet för att hämta nya tabeller."
                         : "Choose municipality and church tax for the tax calculation, manage households, and see where tax tables are fetched from. The app calls public APIs and needs internet to fetch new tables."),
        ]
    }

    private var step: TourStep { steps[stepIndex] }
    private var isLast: Bool { stepIndex == steps.count - 1 }

    private var privacyURL: URL {
        URL(string: "https://marcusisinger.github.io/ekonomi-app/")!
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
                Text(step.body)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .fixedSize(horizontal: false, vertical: true)

                if stepIndex == 0 {
                    VStack(spacing: 16) {
                        Text(swedish
                             ? "Får Riksdaler skicka kommun och år till Skatteverket och SCB för att hämta offentliga skattetabeller? Dina ekonomiska uppgifter stannar kvar på enheten."
                             : "May Riksdaler send municipality and year to Skatteverket and SCB to fetch public tax tables? Your household financial data stays on this device.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button(swedish ? "Läs integritetspolicyn" : "Read the privacy policy") {
                            showPrivacy = true
                        }
                        .accessibilityIdentifier("tour.privacyPolicy")
                        HStack(spacing: 12) {
                            Button {
                                sharingChoice = EconomyKit.ReferenceDataSharing.declined.rawValue
                            } label: {
                                Text(swedish ? "Nej tack" : "No thanks")
                                    .accessibilityIdentifier("tour.sharingDeclined")
                            }
                            .buttonStyle(.bordered)
                            Button {
                                sharingChoice = EconomyKit.ReferenceDataSharing.allowed.rawValue
                            } label: {
                                Text(swedish ? "Ja, hämta tabeller" : "Yes, fetch tables")
                                    .accessibilityIdentifier("tour.sharingAllowed")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .padding(.horizontal, 32)
                } else if let tab = step.tab {
                    Button {
                        finish(jumpTo: tab)
                    } label: {
                        Text(swedish ? "Visa fliken" : "Show this tab")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .padding(.horizontal, 32)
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
                    Button(swedish ? "Hoppa över" : "Skip") {
                        // Skipping the tour must not silently grant consent.
                        if sharingChoice == EconomyKit.ReferenceDataSharing.undecided.rawValue {
                            sharingChoice = EconomyKit.ReferenceDataSharing.declined.rawValue
                        }
                        finish()
                    }
                    .tint(.secondary)
                    .accessibilityIdentifier("tour.skip")
                    Spacer()
                    if stepIndex > 0 {
                        Button(swedish ? "Tillbaka" : "Back") {
                            stepIndex -= 1
                        }
                    }
                    Button {
                        if stepIndex == 0 && sharingChoice == EconomyKit.ReferenceDataSharing.undecided.rawValue {
                            // Require an explicit choice before continuing.
                            return
                        }
                        if isLast { finish() } else { stepIndex += 1 }
                    } label: {
                        Text(isLast ? (swedish ? "Börja" : "Get started") : (swedish ? "Nästa" : "Next"))
                            .accessibilityIdentifier("tour.next")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(stepIndex == 0 && sharingChoice == EconomyKit.ReferenceDataSharing.undecided.rawValue)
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
            .fullScreenCover(isPresented: $showPrivacy) {
                TourSafariView(url: privacyURL)
            }
        }
    }

    private func finish(jumpTo tab: EconomyTab? = nil) {
        hasShownOnboarding = true
        if let tab { EconomyStore.shared.requestTab(tab) }
    }
}
#endif
