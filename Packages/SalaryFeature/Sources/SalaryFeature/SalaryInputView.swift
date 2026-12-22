#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import SlidingRuler
import CircularProgress

struct SalaryInput2 : View {
    private var skatteverket = Skatt()
    let settings: CalcSettings
    var skattekolumner: SkattekolumnRow?
    @State private var justAddedIncome = false
    @ObservedObject private var householdStore = HouseholdStore.shared
    /// The member comes from the shared top-bar pick (HouseholdStore).
    private var selectedMember: HouseholdMember? { householdStore.selectedMember }
    
    init(settings: CalcSettings, skattekolumner: SkattekolumnRow? = nil) {
        self.settings = settings
        self.skattekolumner = skattekolumner
    }
    
    /// The picked member's gross monthly salary (legacy shared value when no
    /// member is picked or the member has no own salary yet).
    private var memberSalary: Int {
        settings.salary(forMemberID: selectedMember?.id)
    }

    // Lön avrundad till närmaste 100 kr, som i övriga appen
    private var roundedSalary: Int {
        100 * Int(Double(memberSalary) / 100)
    }

    private static let krFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = " "
        f.maximumFractionDigits = 0
        return f
    }()

    private func kr(_ value: Int) -> String { Self.krFormatter.string(from: NSNumber(value: value)) ?? "\(value)" }
    
    private var skatt: Int {
        guard let kolumner = skattekolumner, memberSalary > 0 else { return 0 }
        return skatteverket.getSkatt(lön: roundedSalary, kolumn: settings.kolumn, skattekolumner: kolumner)
    }

    // Rulern har ett minimum (10 000) men lönen kan vara 0 (inte angiven).
    // Position 10 000 används då bara för att visa rulern; texten visar "–".
    private var salaryBinding: Binding<Double> {
        Binding(
            get: { Double(memberSalary == 0 ? 10_000 : memberSalary) },
            set: { settings.setSalary(Int($0), forMemberID: selectedMember?.id) }
        )
    }
    
    var body: some View {
        @Bindable var settings = settings
        
        VStack {
            HStack {
                if let kolumner = skattekolumner {
                    let tabellnrText = kolumner.results.first?.tabellnr ?? "--"
                    Text(EconomyLocale.isSwedish
                         ? "\(settings.kommun), tabell \(tabellnrText)"
                         : "\(settings.kommun), table \(tabellnrText)").bold()
                }
                else {
                    Text(EconomyLocale.isSwedish ? "Välj kommun i Inställningar" : "Choose a municipality in Settings")
                }
            }
            .padding(.horizontal)
            
            if skattekolumner != nil {
                
                CircularProgressView(
                    count: skatt, 
                    total: roundedSalary, 
                    progress: roundedSalary > 0 ? Double(roundedSalary - skatt) / Double(roundedSalary) : 0, 
                    fill: LinearGradient(gradient: Gradient(colors: [.green, .green]), startPoint: .leading, endPoint: .trailing), 
                    lineWidth: 7, 
                    showText: false).frame(width:40, height:40)
            }

            HStack {
                VStack {
                    Text(EconomyLocale.isSwedish ? "Månadslön" : "Monthly salary")
                    // One line only: flexible width + shrink instead of
                    // wrapping "196 500 kr" across two lines.
                    Text(memberSalary == 0 ? "–" : "\(kr(roundedSalary)) kr").bold().font(.title)
                        .lineLimit(1).minimumScaleFactor(0.75)
                }.frame(maxWidth: .infinity).padding(.trailing, 10)
                
                if let _ = skattekolumner {
                    
                    VStack {
                        Text(EconomyLocale.isSwedish ? "Efter skatt" : "After tax")
                        Text("\(kr(roundedSalary - skatt)) kr").bold().font(.title)
                            .lineLimit(1).minimumScaleFactor(0.75)
                    }.frame(maxWidth: .infinity).padding(.leading, 10)
                }
            }
            .frame(minHeight: 60)
            SlidingRuler(value: salaryBinding,
                         in: 10_000...250_000,
                         step: 5000,
                         snap: .none,
                         tick: .fraction,
                         formatter: NumberFormatter())
            .mask(
                LinearGradient(gradient: Gradient(colors: [Color.black.opacity(0), Color.black, Color.black, Color.black, Color.black, Color.black, Color.black.opacity(0)]), startPoint: .leading, endPoint: .trailing
                              ))
            .padding(10)
            // Add this salary as a decoupled household income in Budget:
            // the amount is snapshotted, so the ruler can move freely and
            // another income (e.g. a second earner) can be added next.
            Button {
                guard skattekolumner != nil, memberSalary > 0 else { return }
                let title = selectedMember.map {
                    EconomyLocale.isSwedish ? "Nettolön — \($0.name)" : "Net salary — \($0.name)"
                } ?? (EconomyLocale.isSwedish ? "Nettolön" : "Net salary")
                EconomyStore.shared.enqueueIncomeSnapshot(
                    .init(amount: roundedSalary - skatt, title: title))
                justAddedIncome = true
                Task { try? await Task.sleep(nanoseconds: 1_200_000_000); justAddedIncome = false }
            } label: {
                Label(justAddedIncome
                        ? (EconomyLocale.isSwedish ? "Tillagd i budget" : "Added to budget")
                        : (EconomyLocale.isSwedish ? "Lägg till inkomst i budget" : "Add income to budget"),
                      systemImage: justAddedIncome ? "checkmark.circle.fill" : "plus.circle")
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 14).padding(.vertical, 8)
            }
            .buttonStyle(.bordered)
            .disabled(skattekolumner == nil || memberSalary <= 0)
            .padding(.bottom, 12)

            // What these numbers are based on, and where to change it.
            Text(EconomyLocale.isSwedish
                 ? "Beräknat med \(settings.kommun.isEmpty ? "ingen kommun" : settings.kommun), kolumn \(settings.kolumn), år \(settings.år) och \(settings.kyrka ? "med" : "utan") kyrkoavgift. Skattesatser hämtas från Skatteverkets offentliga API. Ändra i Inställningar."
                 : "Calculated using \(settings.kommun.isEmpty ? "no municipality" : settings.kommun), column \(settings.kolumn), year \(settings.år) and \(settings.kyrka ? "with" : "without") church tax. Tax rates are fetched from Skatteverket's public API. Change them in Settings.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .padding(.horizontal)
        }
    }
}

struct SalaryInput_Previews2: PreviewProvider {
    static var previews: some View {
        VStack {
            SalaryInput2(settings: CalcSettings())
        }
    }
}

#endif
