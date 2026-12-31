#if canImport(SwiftUI)
import SwiftUI

/// Paywall for the one-time Pro purchase. Shown from Settings and from
/// gated taps (second household, linked budget rows, second loan,
/// per-year interest, F-kassa calendar/planning).
public struct PaywallView: View {
    public init() {}

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store = StoreManager.shared
    @StateObject private var economy = EconomyStoreModel()

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(.yellow)
                        Text(EconomyLocale.isSwedish ? "Riksdaler Pro" : "Riksdaler Pro")
                            .font(.title.bold())
                        if store.isTrialActive {
                            Text(EconomyLocale.isSwedish
                                 ? "Du har \(store.trialDaysRemaining) dagar kvar av provperioden"
                                 : "You have \(store.trialDaysRemaining) days of trial left")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }

                if !store.isTrialActive && !store.hasPurchased {
                    Section {
                        Button {
                            Task { await store.purchaseTrial() }
                        } label: {
                            Text(EconomyLocale.isSwedish
                                 ? "Starta 7-dagars provperiod"
                                 : "Start 7-day trial")
                            .bold()
                        }
                        .disabled(store.trialProduct == nil || store.isLoadingProducts)
                        .accessibilityIdentifier("paywall.startTrial")
                        Text(EconomyLocale.isSwedish
                             ? "Prova alla Pro-funktioner gratis i 7 dagar. Därefter låses funktionerna igen. För fortsatt åtkomst krävs ett engångsköp för \(store.product?.displayPrice ?? "99 kr")."
                             : "Try all Pro features free for 7 days. After the trial, they lock again. A one-time purchase of \(store.product?.displayPrice ?? "99 SEK") is required to keep using them.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    } header: {
                        Text(EconomyLocale.isSwedish ? "Provperiod" : "Free trial")
                    }
                }

                Section(EconomyLocale.isSwedish ? "Med Pro" : "With Pro") {
                    feature("house.fill", EconomyLocale.isSwedish ? "Obegränsat med hushåll och medlemmar" : "Unlimited households and members")
                    feature("link", EconomyLocale.isSwedish ? "Länkade rader i budgeten (lån, föräldralön)" : "Linked budget rows (loans, parental leave)")
                    feature("chart.line.uptrend.xyaxis", EconomyLocale.isSwedish ? "Ränta per år och flera lån" : "Per-year interest and multiple loans")
                    feature("calendar", EconomyLocale.isSwedish ? "Planeringskalender och månadssammanställning i föräldrapenningen" : "Planning calendar and monthly breakdown in parental leave")
                }

                Section(EconomyLocale.isSwedish ? "Pro-ikonpaket" : "Pro icon pack") {
                    ProSymbolPromo()
                }

                Section {
                    Button {
                        Task { await store.purchase() }
                    } label: {
                        HStack {
                            Spacer()
                            Text(EconomyLocale.isSwedish
                                 ? "Köp en gång\(store.product.map { " — \($0.displayPrice)" } ?? "")"
                                 : "Buy once\(store.product.map { " — \($0.displayPrice)" } ?? "")")
                                .bold()
                            Spacer()
                        }
                    }
                    .disabled(store.product == nil || store.isLoadingProducts)

                    Button(EconomyLocale.isSwedish ? "Återställ köp" : "Restore purchases") {
                        Task { await store.restore() }
                    }
                    if let error = store.purchaseError {
                        Text(error).foregroundStyle(.red)
                    }
                } footer: {
                    Text(EconomyLocale.isSwedish
                         ? "Provperioden varar 7 dagar och är gratis. Därefter krävs ett engångsköp för att fortsätta använda Pro. Inga prenumerationer. Köpet återställs automatiskt på dina enheter."
                         : "The trial lasts 7 days and is free. Afterwards, a one-time purchase is required to keep using Pro. No subscriptions. Your purchase restores automatically on your devices.")
                }
            }
            .navigationTitle(EconomyLocale.isSwedish ? "Pro" : "Pro")
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(EconomyLocale.isSwedish ? "Stäng" : "Close") { dismiss() }
                }
            }
            .task {
                await store.loadProducts()
                await store.refreshEntitlements()
            }
            .onAppear {
                if store.hasPurchased { dismiss() }
            }
            .onChange(of: store.hasPurchased) { _, purchased in
                if purchased { dismiss() }
            }
        }
    }

    private func feature(_ icon: String, _ text: String) -> some View {
        HStack {
            Image(systemName: icon).foregroundStyle(.tint)
            Text(text)
        }
    }
}
#endif
