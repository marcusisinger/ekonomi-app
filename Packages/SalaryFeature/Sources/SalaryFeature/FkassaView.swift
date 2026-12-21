#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

public struct FkassaView: View {
    // Delade inställningar (hålls synkade med resten av appen)
    let settings: CalcSettings

    public init(settings: CalcSettings) {
        self.settings = settings
    }
    
    @ObservedObject private var householdStore = HouseholdStore.shared
    /// The member comes from the shared top-bar pick (HouseholdStore).
    private var selectedMember: HouseholdMember? { householdStore.selectedMember }

    // Kalenderns plan (samma nyckel som PlanningCalendar)
    @AppStorage("plannedDays") private var plannedDays = ""
    private let calendar = Calendar(identifier: .iso8601)
    
    // Beräkningsstatus
    @State private var isCalculating = false
    @State private var isCalculated = false
    @State private var showError = false
    @State private var errorMessage = ""
    
    // Resultat (nettolön och dagslön hämtas från Skatteverket/SCB)
    @State private var netto = 0
    @State private var dagslön = 0   // dagpenning 8h, efter skatt
    
    private let skatteverket = Skatt()
    private let fkassa = Fkassa()
    
    @ObservedObject private var store = StoreManager.shared
    @State private var showPaywall = false

    // Utläsningar från kalendern. The calendar is Pro: without it the
    // pattern falls back to full-time (7 days, 100 % uttag) and the
    // monthly breakdown is hidden, but the basic max/pattern still works.
    private var plans: [DayPlan] {
        guard store.isPro else { return [] }
        return DayPlans.load(from: plannedDays, calendar: calendar)
    }
    private var daysPerWeek: Int {
        DayPlans.daysPerWeek(plans, calendar: calendar)
    }
    private var uttag: Int {
        DayPlans.averageCoverage(plans)
    }
    
    // Högsta möjliga månad (100 % uttag för hela månaden)
    private var maxPerMånad: Int {
        var m = Double(dagslön) * 31
        if settings.fack { m += Double(settings.salary) / 10 }
        return Int(m)
    }
    
    // En vanlig månad enligt kalenderns mönster (dagar/vecka × uttag)
    private var mönsterPerMånad: Int {
        var m = Double(dagslön) * Double(daysPerWeek) * Double(uttag) / 100 * 4.33
        if daysPerWeek == 7 && uttag == 100 { m += Double(dagslön) * 3 }
        if settings.fack { m += Double(settings.salary) / 10 }
        return Int(m)
    }
    
    private var månader: Double {
        guard daysPerWeek > 0, uttag > 0 else { return 0 }
        return 195.0 / Double(daysPerWeek) / (Double(uttag) / 100) / 4.34
    }
    
    public var body: some View {
        @Bindable var settings = settings
        ScrollView {
                VStack(spacing: 20) {
                    // Planeringskalender (Pro)
                    if store.isPro {
                        planering
                    } else {
                        Button {
                            showPaywall = true
                        } label: {
                            HStack {
                                Image(systemName: "lock.fill")
                                Text(EconomyLocale.isSwedish
                                     ? "Planeringskalender och månadssammanställning är en Pro-funktion"
                                     : "Planning calendar and monthly breakdown are Pro features")
                                Spacer()
                                Image(systemName: "chevron.right")
                            }
                            .padding()
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
                        }
                        .buttonStyle(.plain)
                    }
                    
                    // Underlag: vad beräkningen bygger på + föräldralön
                    VStack(alignment: .leading, spacing: 10) {
                        Text(basisText)
                            .font(.footnote)
                            .foregroundStyle(basisIsOK ? Color.secondary : Color.red)
                        // InfoButton inline with the toggle it explains,
                        // not on its own line below it (easy to miss).
                        HStack {
                            Toggle(isOn: $settings.fack) {
                                Label(EconomyLocale.isSwedish ? "Föräldralön (10%)" : "Parental pay (10%)", systemImage: "person.badge.shield.checkmark")
                            }
                            .toggleStyle(.button)
                            InfoButton(title: EconomyLocale.isSwedish ? "Föräldralön (10%)" : "Parental pay (10%)",
                                       text: EconomyLocale.isSwedish
                                           ? "Slå på detta om personen får 10 % extra från arbetsgivaren i form av föräldralön."
                                           : "Turn this on if the person gets an extra 10 % from their employer as parental pay.")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
                    
                    // Primär åtgärd fullbredd; rensa är sekundär
                    Button(action: beräkna) {
                        if isCalculating {
                            ProgressView()
                        } else {
                            Text(EconomyLocale.isSwedish ? "Beräkna" : "Calculate").fontWeight(.bold)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .disabled(isCalculating)
                    
                    Button(EconomyLocale.isSwedish ? "Rensa" : "Clear", action: reset)
                        .buttonStyle(.bordered)
                        .foregroundStyle(.secondary)
                    
                    // Resultat
                    if isCalculated {
                        results
                        if store.isPro && !monthlyBreakdown.isEmpty {
                            monthlyCard
                        }
                    }
                }
                .padding()
            }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .alert(EconomyLocale.isSwedish ? "Kunde inte beräkna" : "Could not calculate", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
    }
    
    // MARK: - Underlag
    
    private var basisIsOK: Bool {
        settings.salary > 0 && !settings.kommun.isEmpty
    }
    
    private var basisText: String {
        let currency = Locale.current.currencySymbol ?? "kr"
        if settings.salary <= 0 {
            return EconomyLocale.isSwedish
                ? "Ange lön i fliken Lön för att beräkna"
                : "Enter a salary in the Salary tab to calculate"
        }
        if settings.kommun.isEmpty {
            return EconomyLocale.isSwedish ? "Välj kommun i Inställningar" : "Choose a municipality in Settings"
        }
        if plans.isEmpty {
            return EconomyLocale.isSwedish
                ? "Beräknas på \(kr(settings.salary)) \(currency)/mån · kolumn \(settings.kolumn) · år \(settings.år) · inga dagar planerade (7 dagar/vecka, 100 % används)"
                : "Based on \(kr(settings.salary)) \(currency)/month · column \(settings.kolumn) · year \(settings.år) · no days planned (7 days/week, 100 % used)"
        }
        return EconomyLocale.isSwedish
            ? "Beräknas på \(kr(settings.salary)) \(currency)/mån · kolumn \(settings.kolumn) · år \(settings.år) · \(daysPerWeek) dagar/vecka · \(uttag) % uttag (från kalendern)"
            : "Based on \(kr(settings.salary)) \(currency)/month · column \(settings.kolumn) · year \(settings.år) · \(daysPerWeek) days/week · \(uttag) % coverage (from the calendar)"
    }
    
    // MARK: - Resultat
    
    private var results: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Högsta möjliga månad – tydligt märkt
            VStack(alignment: .leading, spacing: 2) {
                Text(EconomyLocale.isSwedish ? "Max per månad" : "Max per month")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text("\(kr(maxPerMånad)) \(Locale.current.currencySymbol ?? "kr")")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.green)
                Text(EconomyLocale.isSwedish ? "Högsta uttag: 100 % för hela månaden" : "Highest coverage: 100 % for the whole month")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            
            Divider()
            
            HStack {
                Text(EconomyLocale.isSwedish ? "Med ditt mönster" : "With your pattern")
                Spacer()
                Text("≈ \(kr(mönsterPerMånad)) \(Locale.current.currencySymbol ?? "kr")/\(EconomyLocale.isSwedish ? "mån" : "month")").bold()
            }
            .font(.subheadline)
            
            // Sekundära detaljer på en rad istället för tre rader
            Text(EconomyLocale.isSwedish
                 ? "Dagslön \(kr(dagslön)) kr · hemma \(svenskDecimal(månader)) mån · lön efter skatt \(kr(netto)) kr/mån"
                 : "Daily rate \(kr(dagslön)) \(Locale.current.currencySymbol ?? "kr") · home \(svenskDecimal(månader)) months · salary after tax \(kr(netto)) \(Locale.current.currencySymbol ?? "kr")/month")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
    }
    
    // MARK: - Månadsvis prognos
    
    private struct MonthRow: Identifiable {
        let id: String        // "2026-09"
        let label: String     // "september 2026"
        let fullDays: Double  // heladagar (uttag-viktat)
        let amount: Int       // beräknad utbetalning
    }
    
    private var monthFormatter: DateFormatter {
        let f = DateFormatter()
        f.locale = EconomyLocale.isSwedish ? Locale(identifier: "sv_SE") : Locale(identifier: "en_US")
        f.dateFormat = "MMMM yyyy"
        return f
    }
    
    /// Månader som faktiskt är ifyllda i kalendern, med beräknad utbetalning
    private var monthlyBreakdown: [MonthRow] {
        guard isCalculated, dagslön > 0 else { return [] }
        
        var actual: [String: (ref: Date, days: Double, amount: Int)] = [:]
        for plan in plans {
            let comps = calendar.dateComponents([.year, .month], from: plan.date)
            guard let year = comps.year, let month = comps.month,
                  let ref = calendar.date(from: comps) else { continue }
            let key = String(format: "%04d-%02d", year, month)
            let entry = actual[key] ?? (ref, 0, 0)
            actual[key] = (entry.ref,
                           entry.days + Double(plan.coverage) / 100,
                           entry.amount + Int(Double(dagslön) * Double(plan.coverage) / 100))
        }
        
        return actual
            .sorted { $0.value.ref < $1.value.ref }
            .map { key, value in
                MonthRow(id: key,
                         label: monthFormatter.string(from: value.ref),
                         fullDays: value.days,
                         amount: value.amount)
            }
    }
    
    private var monthlyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(EconomyLocale.isSwedish ? "Planerade månader" : "Planned months")
                .font(.headline)
            
            ForEach(monthlyBreakdown) { row in
                HStack {
                    Text(row.label)
                    Spacer()
                    Text("\(svenskDecimal(row.fullDays)) d")
                        .foregroundStyle(.secondary)
                    Text("≈ \(kr(row.amount)) \(Locale.current.currencySymbol ?? "kr")")
                        .bold()
                        .frame(minWidth: 110, alignment: .trailing)
                }
                .font(.subheadline)
                if row.id != monthlyBreakdown.last?.id {
                    Divider()
                }
            }
            
            Divider()
            HStack {
                Text(EconomyLocale.isSwedish ? "Total" : "Total").bold()
                Spacer()
                Text("\(svenskDecimal(monthlyBreakdown.reduce(0) { $0 + $1.fullDays })) d")
                    .foregroundStyle(.secondary)
                Text("≈ \(kr(monthlyBreakdown.reduce(0) { $0 + $1.amount })) \(Locale.current.currencySymbol ?? "kr")")
                    .bold()
                    .frame(minWidth: 110, alignment: .trailing)
            }
            .font(.subheadline)
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
    }
    
    // MARK: - Planering
    
    private var planering: some View {
        // No heading/hint here: the calendar legend explains tapping.
        PlanningCalendar(dagslön: isCalculated ? dagslön : nil)
    }
    
    // MARK: - Åtgärder
    
    @MainActor
    private func beräkna() {
        if settings.salary <= 0 {
            errorMessage = EconomyLocale.isSwedish
                ? "Ange lön i fliken Lön först."
                : "Enter a salary in the Salary tab first."
            showError = true
            return
        }
        if settings.kommun == "" {
            errorMessage = EconomyLocale.isSwedish
                ? "Välj kommun i Inställningar först."
                : "Choose a municipality in Settings first."
            showError = true
            return
        }
        
        isCalculating = true
        
        Task {
            do {
                let (tabellnr, _, _, _, _) = try await skatteverket.getSkattetabell(kommun: settings.kommun, kyrka: settings.kyrka, år: settings.år)
                let skatt = try await skatteverket.getSkattFromKolumn(tabell: tabellnr, lön: settings.salary, år: settings.år, kolumn: settings.kolumn)
                // Dagslönet är oberoende av dagar/uttag – hämta det från Fkassa-modellen
                let (_, dagslönRate) = try await fkassa.getUtbetalning(lön: settings.salary, dagar: daysPerWeek, omfattning: uttag, facklig: settings.fack, år: settings.år)
                
                self.netto = settings.salary - skatt
                self.dagslön = dagslönRate
                self.isCalculated = true
                // Share the computed monthly parental benefit with the other tabs,
                // tied to the selected household member when one is chosen.
                EconomyStore.shared.update {
                    $0.parentalLeaveMonthly = self.mönsterPerMånad
                    if let member = self.selectedMember {
                        $0.parentalLeaveByPerson = [EconomyValues.PersonBenefit(id: member.id, name: member.name, monthly: self.mönsterPerMånad)]
                    }
                }
            } catch {
                self.errorMessage = EconomyLocale.isSwedish
                    ? "Kunde inte nå de offentliga API:erna. Kontrollera din uppkoppling och försök igen."
                    : "Could not reach the public APIs. Check your connection and try again."
                self.showError = true
            }
            self.isCalculating = false
        }
    }
    
    private func reset() {
        // Rensar resultatet och kalenderns planerade dagar – lönen påverkas inte
        netto = 0
        dagslön = 0
        isCalculating = false
        isCalculated = false
        plannedDays = ""
        EconomyStore.shared.update {
            $0.parentalLeaveMonthly = nil
            $0.parentalLeaveByPerson = []
        }
    }
    
    private func kr(_ amount: Int) -> String {
        formatter.string(from: NSNumber(value: amount)) ?? "0"
    }
    
    private func svenskDecimal(_ value: Double) -> String {
        String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }
}

struct FkassaView_Previews: PreviewProvider {
    static var previews: some View {
        FkassaView(settings: CalcSettings())
    }
}

#endif
