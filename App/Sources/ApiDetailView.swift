#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

struct ApiDetailView: View {
    let endpoint: ApiEndpoint
    @State private var testing = false
    @State private var statusRevision = 0

    var body: some View {
        List {
            Section {
                HStack {
                    apiStatusDot(endpoint.id)
                    Text(statusLabel)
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
                .disabled(testing)
                .accessibilityIdentifier("api.testButton")
            } header: {
                Text("Status")
            } footer: {
                Text(EconomyLocale.isSwedish
                     ? "Testa om API:et svarar. Testet kräver att delning av kommun och år är aktiverad. Status sparas på enheten."
                     : "Test whether the API responds. Testing requires sharing municipality and year. Status is stored on this device.")
            }
        }
        .navigationTitle(endpoint.name)
        .navigationBarTitleDisplayMode(.inline)
        .onReceive(NotificationCenter.default.publisher(for: ApiStatus.didChangeNotification)) { _ in
            statusRevision += 1
        }
        .id(statusRevision)
    }

    private var statusLabel: String {
        if ApiStatus.isOk(endpoint.id) {
            return EconomyLocale.isSwedish ? "Tillgänglig" : "Reachable"
        }
        if ApiStatus.lastSuccess(endpoint.id) != nil {
            return EconomyLocale.isSwedish ? "Senaste test misslyckades" : "Last test failed"
        }
        return EconomyLocale.isSwedish ? "Inte testad" : "Not tested"
    }
}
#endif
