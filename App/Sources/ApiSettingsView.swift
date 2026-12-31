#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

struct ApiEndpoint: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let url: String
}

enum ApiCatalog {
    // Public data APIs only — the app is not affiliated with any of them.
    static let endpoints: [ApiEndpoint] = [
        ApiEndpoint(id: ApiStatus.skatteverket, name: "Public API — skattetabeller", url: "https://skatteverket.entryscape.net"),
        ApiEndpoint(id: ApiStatus.scb, name: "Public API — prisbasbelopp m.m.", url: "https://api.scb.se"),
        ApiEndpoint(id: ApiStatus.riksbank, name: "Public API — referensränta", url: "https://api.riksbank.se"),
    ]
}

struct ApiSettingsView: View {
    var body: some View {
        List {
            Section {
                ForEach(ApiCatalog.endpoints) { endpoint in
                    NavigationLink(destination: ApiDetailView(endpoint: endpoint)) {
                        HStack {
                            apiStatusDot(endpoint.id)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(endpoint.name)
                                apiLastFetchedText(endpoint.id)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                    }
                    .accessibilityIdentifier("api-row-\(endpoint.id)")
                }
            } header: {
                Text(EconomyLocale.isSwedish ? "API:er" : "APIs")
            } footer: {
                Text(EconomyLocale.isSwedish
                     ? "Appen hämtar skattesatser, prisbasbelopp och referensränta från dessa offentliga API:er. Vi är inte anslutna till någon av dem. Status uppdateras vid varje anrop."
                     : "The app fetches tax rates, the base amount and the reference rate from these public APIs. We are not affiliated with any of them. Status is updated on every request.")
            }
        }
        .navigationTitle(EconomyLocale.isSwedish ? "API:er" : "APIs")
        .navigationBarTitleDisplayMode(.inline)
    }
}

func apiStatusDot(_ id: String) -> some View {
    Circle()
        .fill(apiDotColor(id))
        .frame(width: 10, height: 10)
}

func apiDotColor(_ id: String) -> Color {
    if ApiStatus.isOk(id) { return .green }
    if ApiStatus.lastSuccess(id) != nil { return .red }
    return .gray
}

@ViewBuilder
func apiLastFetchedText(_ id: String) -> some View {
    if let last = ApiStatus.lastSuccess(id) {
        Text((EconomyLocale.isSwedish ? "Senast hämtad " : "Last fetched ") + last.formatted(.relative(presentation: .named)))
    } else {
        Text(EconomyLocale.isSwedish ? "Aldrig hämtad" : "Never fetched")
    }
}
#endif
