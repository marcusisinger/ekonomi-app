#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

struct ApiDetailView: View {
    let endpoint: ApiEndpoint
    @State private var testing = false
    @State private var statusRevision = 0
    @AppStorage(ReferenceDataSharing.storageKey) private var referenceDataSharing = ReferenceDataSharing.undecided.rawValue

    private var canTest: Bool {
        referenceDataSharing == ReferenceDataSharing.allowed.rawValue
    }

    var body: some View {
        List {
            Section {
                HStack {
                    apiStatusDot(endpoint.id, sharingAllowed: canTest)
                    Text(statusLabel)
                        .accessibilityIdentifier("api.status")
                }
                Text(endpoint.url)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("api.url")
                apiLastFetchedText(endpoint.id)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button(EconomyLocale.isSwedish ? "Testa API" : "Test API") {
                    testing = true
                    Task {
                        _ = await ApiStatus.probe(endpoint.id, urlString: endpoint.url)
                        testing = false
                    }
                }
                .disabled(testing || !canTest)
                .foregroundStyle(canTest && !testing ? .blue : .secondary)
                .accessibilityIdentifier("api.testButton")
            } header: {
                Text("Status")
            } footer: {
                Text(testExplanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("api.testExplanation")
            }
        }
        .navigationTitle(endpoint.name)
        .navigationBarTitleDisplayMode(.inline)
        .onReceive(NotificationCenter.default.publisher(for: ApiStatus.didChangeNotification)) { _ in
            statusRevision += 1
        }
        .id(statusRevision)
    }

    private var testExplanation: String {
        if !canTest {
            return EconomyLocale.isSwedish
                ? "Testa API är avstängt eftersom delning av kommun och år är avstängd. Aktivera delning i Inställningar för att testa."
                : "Test API is disabled because sharing municipality and year is off. Enable sharing in Settings to test."
        }
        return EconomyLocale.isSwedish
            ? "Testa om API:et svarar. Status sparas på enheten."
            : "Test whether the API responds. Status is stored on this device."
    }

    private var statusLabel: String {
        switch ApiStatus.state(endpoint.id, sharingAllowed: canTest) {
        case .unknown:
            return EconomyLocale.isSwedish ? "Okänd" : "Unknown"
        case .reachable:
            return EconomyLocale.isSwedish ? "Tillgänglig" : "Reachable"
        case .failed:
            return EconomyLocale.isSwedish ? "Senaste test misslyckades" : "Last test failed"
        case .notTested:
            return EconomyLocale.isSwedish ? "Inte testad" : "Not tested"
        }
    }
}
#endif
