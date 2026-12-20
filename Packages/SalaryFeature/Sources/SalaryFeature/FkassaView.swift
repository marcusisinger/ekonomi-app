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
    /// Which household member this calculation belongs to (persisted).
    @AppStorage("fkassaPersonID") private var fkassaPersonID = ""
    /// The selected member, if the stored id still matches a member.
    private var selectedMember: HouseholdMember? {
        let id = UUID(uuidString: fkassaPersonID)
        return householdStore.household.member(id: id)
    }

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
    
    // Utläsningar från kalendern
    private var plans: [DayPlan] {
        DayPlans.load(from: plannedDays, calendar: calendar)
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
        var m = Double(dagslön) * Double(daysPerWeek) * Double(uttag) / 100 * 4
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
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if !householdStore.household.members.isEmpty {
                        Picker("Person", selection: $fkassaPersonID) {
                            ForEach(householdStore.household.members) { member in
                                Text(member.name).tag(member.id.uuidString)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    // Planeringskalender
                    planering
                    
                    // Underlag: vad beräkningen bygger på + föräldralön
                    VStack(alignment: .leading, spacing: 10) {
                        Text(basisText)
                            .font(.footnote)
                            .foregroundStyle(basisIsOK ? Color.secondary : Color.red)
                        Toggle(isOn: $settings.fack) {
                            Label("Föräldralön (10%)", systemImage: "person.badge.shield.checkmark")
                        }
                        .toggleStyle(.button)
                    InfoButton(title: "Föräldralön (10%)", body: "Slå på detta om personen får 10 % extra från arbetsgivaren i form av föräldralön.")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
                    
                    // Primär åtgärd fullbredd; rensa är sekundär
                    Button(action: beräkna) {
                        if isCalculating {
                            ProgressView()
                        } else {
                            Text("Beräkna").fontWeight(.bold)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .disabled(isCalculating)
                    
                    Button("Rensa", action: reset)
                        .buttonStyle(.bordered)
                        .foregroundStyle(.secondary)
                    
                    // Resultat
                    if isCalculated {
                        results
                        if !monthlyBreakdown.isEmpty {
                            monthlyCard
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Föräldrapenning")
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
            .alert("Kunde inte beräkna", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }
    
    // MARK: - Underlag
    
    private var basisIsOK: Bool {
        settings.salary > 0 && !settings.kommun.isEmpty
    }
    
    private var basisText: String {
        if settings.salary <= 0 {
            return "Ange lön i fliken Lön för att beräkna"
        }
        if settings.kommun.isEmpty {
            return "Välj kommun i Inställningar"
        }
        if plans.isEmpty {
            return "Beräknas på \(kr(settings.salary)) kr/mån · kolumn \(settings.kolumn) · år \(settings.år) · inga dagar planerade (7 dagar/vecka, 100 % används)"
        }
        return "Beräknas på \(kr(settings.salary)) kr/mån · kolumn \(settings.kolumn) · år \(settings.år) · \(daysPerWeek) dagar/vecka · \(uttag) % uttag (från kalendern)"
    }
    
    // MARK: - Resultat
    
    private var results: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Högsta möjliga månad – tydligt märkt
            VStack(alignment: .leading, spacing: 2) {
                Text("Max per månad")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text("\(kr(maxPerMånad)) kr")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.green)
                Text("Högsta uttag: 100 % för hela månaden")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            
            Divider()
            
            HStack {
                Text("Med ditt mönster")
                Spacer()
                Text("≈ \(kr(mönsterPerMånad)) kr/mån").bold()
            }
            .font(.subheadline)
            
            // Sekundära detaljer på en rad istället för tre rader
            Text("Dagslön \(kr(dagslön)) kr · hemma \(svenskDecimal(månader)) mån · lön efter skatt \(kr(netto)) kr/mån")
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
    
    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "sv_SE")
        f.dateFormat = "MMMM yyyy"
        return f
    }()
    
    /// Månader som faktiskt är ifyllda i kalendern, med beräknad utbetalning
    private var monthlyBreakdown: [MonthRow] {
        guard isCalculated, dagslön > 0 else { return [] }
        
        var actual: [String: (ref: Date, days: Double, amount: Int)] = [:]
        for plan in plans {
            let comps = calendar.dateComponents([.year, .month], from: plan.date)
            guard let ref = calendar.date(from: comps) else { continue }
            let key = String(format: "%04d-%02d", comps.year!, comps.month!)
            let entry = actual[key] ?? (ref, 0, 0)
            actual[key] = (entry.ref,
                           entry.days + Double(plan.coverage) / 100,
                           entry.amount + Int(Double(dagslön) * Double(plan.coverage) / 100))
        }
        
        return actual
            .sorted { $0.value.ref < $1.value.ref }
            .map { key, value in
                MonthRow(id: key,
                         label: Self.monthFormatter.string(from: value.ref),
                         fullDays: value.days,
                         amount: value.amount)
            }
    }
    
    private var monthlyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Planerade månader")
                .font(.headline)
            
            ForEach(monthlyBreakdown) { row in
                HStack {
                    Text(row.label)
                    Spacer()
                    Text("\(svenskDecimal(row.fullDays)) d")
                        .foregroundStyle(.secondary)
                    Text("≈ \(kr(row.amount)) kr")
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
                Text("Total").bold()
                Spacer()
                Text("\(svenskDecimal(monthlyBreakdown.reduce(0) { $0 + $1.fullDays })) d")
                    .foregroundStyle(.secondary)
                Text("≈ \(kr(monthlyBreakdown.reduce(0) { $0 + $1.amount })) kr")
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
            errorMessage = "Ange lön i fliken Lön först."
            showError = true
            return
        }
        if settings.kommun == "" {
            errorMessage = "Välj kommun i fliken Lön först."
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
                self.errorMessage = "Kunde inte nå de offentliga API:erna. Kontrollera din uppkoppling och försök igen."
                self.showError = true
            }
            self.isCalculating = false
        }
    }
    
    private func reset() {
        // Rensar resultatet och kalenderns planerade dagar – lönen påverkas inte
        netto = 0
        dagslön = 0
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
