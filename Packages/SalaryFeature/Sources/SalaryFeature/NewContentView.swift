#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Lön tab content: the salary ruler centered vertically in the available
/// space, plus a gearshape button for the global Settings screen. The tax-table
/// fetch that used to live in SkatteView happens here so SalaryInput2 always
/// has the kolumner it needs. All user-configurable parameters now live in
/// Settings; this view only reads them from CalcSettings.
struct NewContentView: View {
    var settings: CalcSettings
    @State private var skattekolumner: SkattekolumnRow? = nil
    private let skatteverket = Skatt()

    init(settings: CalcSettings) {
        self.settings = settings
        // Paint instantly from the disk cache; `.task` refreshes in the background.
        _skattekolumner = State(initialValue: Skatt.cachedKolumner(kommun: settings.kommun, kyrka: settings.kyrka, år: settings.år))
    }

    var body: some View {
        // NavigationStack so the Settings gear sits in the toolbar exactly
        // like in the other tabs (topBarTrailing).
        NavigationStack {
            // Centered vertically in the remaining space (the ruler used to sit high).
            SalaryInput2(settings: settings, skattekolumner: skattekolumner)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle(EconomyLocale.isSwedish ? "Lön" : "Salary")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            SettingsRequester.shared.request()
                        } label: {
                            Image(systemName: "gearshape")
                        }
                    }
                }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .task(id: "\(settings.kommun)-\(settings.kyrka)-\(settings.år)") {
            await refetchKolumner()
        }
    }

    private func refetchKolumner() async {
        guard !settings.kommun.isEmpty else { return }
        do {
            let (tabellnr, _, _, _, _) = try await skatteverket.getSkattetabell(
                kommun: settings.kommun, kyrka: settings.kyrka, år: settings.år)
            if tabellnr > 0 {
                skattekolumner = try await skatteverket.getSkattekolumner(tabell: tabellnr, år: settings.år)
            } else {
                skattekolumner = nil
            }
        } catch {
            skattekolumner = nil
        }
    }
}

struct NewContentView_Previews: PreviewProvider {
    static var previews: some View {
        NewContentView(settings: CalcSettings())
    }
}

#endif