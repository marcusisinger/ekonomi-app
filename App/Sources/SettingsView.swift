#if canImport(SwiftUI)
import SwiftUI
import SalaryFeature
import EconomyKit

/// Global settings screen, reachable from every tab via the gearshape button.
/// Holds the user-configurable parameters that used to live inside the Lön tab
/// (CalcSettings) plus connectivity status for the external APIs the app uses.
struct SettingsView: View {
    @Bindable private var settings = CalcSettings.shared
    @State private var testing: Set<String> = []
    // Tax-table info for the selected kommun (moved here from the old SkatteView).
    @State private var tabellnr: Int? = nil
    @State private var totalSats: Double = 0
    @State private var taxFootnote: String = ""
    private let skatteverket = Skatt()

    private let endpoints: [(id: String, name: String, url: String)] = [
        (ApiStatus.skatteverket, "Skatteverket — skattetabeller", "https://skatteverket.entryscape.net"),
        (ApiStatus.scb, "SCB — prisbasbelopp m.m.", "https://api.scb.se"),
        (ApiStatus.riksbank, "Riksbank — referensränta", "https://api.riksbank.se"),
    ]

    private var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    var body: some View {
        List {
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
                Toggle("Kyrkoavgift", isOn: $settings.kyrka)
                Toggle("Föräldralön (10%)", isOn: $settings.fack)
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
                Text("Appen hämtar skattesatser, prisbasbelopp och referensränta från dessa tjänster. Status uppdateras vid varje anrop.")
            }
        }
        .navigationTitle("Inställningar")
        .task(id: "\(settings.kommun)-\(settings.kyrka)-\(settings.år)") {
            await refetchTax()
        }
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