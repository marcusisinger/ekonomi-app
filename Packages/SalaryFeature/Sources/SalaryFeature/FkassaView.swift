#if os(iOS)
import SwiftUI
import EconomyKit

public struct FkassaView: View {
    // Delade inställningar (hålls synkade med resten av appen)
    let settings: CalcSettings
    private let onApiStatusChange: () -> Void

    public init(settings: CalcSettings, onApiStatusChange: @escaping () -> Void = {}) {
        self.settings = settings
        self.onApiStatusChange = onApiStatusChange
    }
    
    @ObservedObject private var householdStore = HouseholdStore.shared
    /// The member comes from the shared top-bar pick (HouseholdStore).
    private var selectedMember: HouseholdMember? { householdStore.selectedMember }

    // Kalenderns plan (samma nyckel som PlanningCalendar), per person.
    private let calendar = Calendar(identifier: .iso8601)

    private var plannedDays: String {
        if let id = selectedMember?.id {
            let key = "plannedDays.\(id.uuidString)"
            if let value = UserDefaults.standard.string(forKey: key) { return value }
            // One-time migration: the pre-person plan belongs to the
            // first member who opens this view.
            let legacy = UserDefaults.standard.string(forKey: "plannedDays") ?? ""
            if !legacy.isEmpty {
                UserDefaults.standard.set(legacy, forKey: key)
                UserDefaults.standard.removeObject(forKey: "plannedDays")
            }
            return legacy
        }
        return UserDefaults.standard.string(forKey: "plannedDays") ?? ""
    }

    /// Non-mutating writer for the current member's plan.
    private func setPlannedDays(_ value: String) {
        let key = selectedMember.map { "plannedDays.\($0.id.uuidString)" } ?? "plannedDays"
        UserDefaults.standard.set(value, forKey: key)
    }
    
    // Beräkningsstatus
    @State private var isCalculating = false
    @State private var isCalculated = false
    /// Fingerprint of the inputs the shown result was computed from.
    /// When it differs from `currentFingerprint` the result is stale —
    /// either a recalculation is in flight or the last one failed.
    @State private var calculatedFingerprint: String = ""
    /// Debounced auto-calculation task (the API calls are network-bound).
    @State private var calcTask: Task<Void, Never>?
    @State private var calculationGeneration = 0
    @State private var showError = false
    @State private var errorMessage = ""
    
    // Resultat (nettolön och dagslön hämtas från Skatteverket/SCB)
    @State private var netto = 0
    @State private var dagslön = 0   // dagpenning 8h, efter skatt
    /// Effective tax rate from the last calculation (skatt / lön), used to tax
    /// föräldralön. Falls back to 30 % before the first calculation.
    @State private var lastTaxRate: Double = 0.30
    @State private var showResetConfirmation = false
    /// Bumped by the calendar on every plan edit so this view re-reads the
    /// plan from storage (basis text, monthly breakdown). The plan lives
    /// in UserDefaults, so without this the parent only refreshes on
    /// incidental state changes — the old Beräkna button used to force it.
    @State private var planRevision = 0

    /// Weeks per month: 365.25 / 12 / 7 ≈ 4.348. One constant everywhere so
    /// the pattern estimate and the "home" estimate cannot drift apart.
    private static let weeksPerMonth = 365.25 / 12.0 / 7.0

    /// Gross monthly salary of the picked member (legacy shared value when
    /// no member is picked or the member has no own salary yet).
    private var memberSalary: Int {
        settings.salary(forMemberID: selectedMember?.id)
    }

    private var currentFingerprint: String {
        "\(selectedMember?.id.uuidString ?? "none")|\(memberSalary)|\(settings.kommun)|\(settings.kyrka(forMemberID: selectedMember?.id))|\(settings.kolumn)|\(settings.år)|\(settings.fack(forMemberID: selectedMember?.id))|\(sgiBasis)|\(daysPerWeek)|\(uttag)|\(settings.taxCacheRevision)"
    }

    /// SGI basis for the föräldrapenning calculation: the full-time
    /// salary when the member's SGI is protected at full-time level,
    /// otherwise the actual (part-time) monthly salary.
    private var sgiBasis: Int {
        if settings.sgiUsesFullTime(forMemberID: selectedMember?.id),
           let fullTime = settings.fullTimeSalary(forMemberID: selectedMember?.id) {
            return fullTime
        }
        return memberSalary
    }

    /// True when the calculation uses a full-time SGI basis above the
    /// actual part-time pay — the case the SGI-protection warning covers.
    private var usesFullTimeSGIBasis: Bool {
        sgiBasis > memberSalary
    }

    /// Per-member SGI full-time toggle: edits the picked member's own
    /// flag, falling back to the full-time-salary default when unset.
    private var sgiBinding: Binding<Bool> {
        Binding(
            get: { settings.sgiUsesFullTime(forMemberID: self.selectedMember?.id) },
            set: { settings.setSgiUsesFullTime($0, forMemberID: self.selectedMember?.id) }
        )
    }

    /// Per-member parental-pay toggle: edits the picked member's own
    /// flag, falling back to the shared default when unset.
    private var fackBinding: Binding<Bool> {
        Binding(
            get: { settings.fack(forMemberID: self.selectedMember?.id) },
            set: { settings.setFack($0, forMemberID: self.selectedMember?.id) }
        )
    }

    /// True when the displayed result was computed from different inputs
    /// than the ones currently shown (recalculation pending or failed).
    private var isStale: Bool {
        isCalculated && calculatedFingerprint != currentFingerprint
    }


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
    
    // Högsta möjliga månad (100 % uttag för hela månaden, 31 dagar)
    private var maxPerMånad: Int {
        var m = Double(dagslön) * 31
        if settings.fack(forMemberID: selectedMember?.id) { m += Double(memberSalary) / 10 * (1 - lastTaxRate) }
        return Int(m)
    }

    // En vanlig månad enligt kalenderns mönster (dagar/vecka × uttag).
    // 7 dagar/vecka × 100 % = 30.44 dagar — aldrig fler än en månad rymmer.
    private var mönsterPerMånad: Int {
        var m = Double(dagslön) * Double(daysPerWeek) * Double(uttag) / 100 * Self.weeksPerMonth
        if settings.fack(forMemberID: selectedMember?.id) { m += Double(memberSalary) / 10 * (1 - lastTaxRate) }
        return Int(m)
    }

    private var månader: Double {
        guard daysPerWeek > 0, uttag > 0 else { return 0 }
        return 195.0 / Double(daysPerWeek) / (Double(uttag) / 100) / Self.weeksPerMonth
    }
    
    public var body: some View {
        @Bindable var settings = settings
        // Reading planRevision makes the body re-evaluate when the
        // calendar edits a day, so `plans` below is never stale.
        let _ = planRevision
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
                        if usesFullTimeSGIBasis && !settings.hideSgiWarning {
                            Label(EconomyLocale.isSwedish
                                  ? "Varning: detta förutsätter att din SGI är skyddad på heltidnivå under deltid — t.ex. genom att fylla tomma dagar med föräldrapenning. Är din SGI istället baserad på deltidsinkomsten, stäng av SGI från heltidslön nedan."
                                  : "Warning: this assumes your SGI is protected at the full-time level while working part-time — e.g. by filling empty days with parental benefit. If your SGI is instead based on part-time income, turn off SGI from full-time salary below.",
                                  systemImage: "exclamationmark.triangle")
                                .font(.footnote)
                                .foregroundStyle(.orange)
                        }
                        // InfoButton inline with the toggle it explains,
                        // not on its own line below it (easy to miss).
                        HStack {
                            Toggle(isOn: fackBinding) {
                                Label(EconomyLocale.isSwedish ? "Föräldralön (10%)" : "Parental pay (10%)", systemImage: "person.badge.shield.checkmark")
                            }
                            .toggleStyle(.button)
                            InfoButton(title: EconomyLocale.isSwedish ? "Föräldralön (10%)" : "Parental pay (10%)",
                                       text: EconomyLocale.isSwedish
                                           ? "Slå på detta om personen får 10 % extra från arbetsgivaren i form av föräldralön."
                                           : "Turn this on if the person gets an extra 10 % from their employer as parental pay.")
                        }
                        HStack {
                            Toggle(isOn: sgiBinding) {
                                Label(EconomyLocale.isSwedish ? "SGI från heltidslön" : "SGI from full-time salary", systemImage: "shield.lefthalf.filled")
                            }
                            .toggleStyle(.button)
                            InfoButton(title: EconomyLocale.isSwedish ? "SGI från heltidslön" : "SGI from full-time salary",
                                       text: EconomyLocale.isSwedish
                                           ? "Föräldrapenningen beräknas på din SGI. Vid deltid är SGI normalt baserad på deltidsinkomsten, men kan behållas på heltidnivå om tomma dagar fylls med föräldrapenning. Slå på detta bara om din SGI faktiskt är på heltidnivå."
                                           : "Parental benefit is calculated on your SGI. With part-time work, SGI is normally based on part-time income, but it can be kept at the full-time level if empty days are filled with parental benefit. Only turn this on if your SGI is actually at the full-time level.")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
                    
                    // Beräkningen sker automatiskt när underlaget ändras.
                    if isCalculating {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text(EconomyLocale.isSwedish ? "Beräknar…" : "Calculating…")
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                    
                    Button(EconomyLocale.isSwedish ? "Rensa" : "Clear", action: { showResetConfirmation = true })
                        .buttonStyle(.bordered)
                        .foregroundStyle(.secondary)
                    .confirmationDialog(EconomyLocale.isSwedish ? "Rensa allt?" : "Clear everything?",
                                        isPresented: $showResetConfirmation, titleVisibility: .visible) {
                        Button(EconomyLocale.isSwedish ? "Rensa" : "Clear", role: .destructive, action: reset)
                        Button(EconomyLocale.isSwedish ? "Avbryt" : "Cancel", role: .cancel) {}
                    } message: {
                        Text(EconomyLocale.isSwedish
                             ? "Resultatet och alla dagar i kalendern raderas. Lönen påverkas inte."
                             : "The result and all days in the calendar are deleted. Your salary is not affected.")
                    }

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
            .onAppear { scheduleAutoCalculate() }
            .onChange(of: currentFingerprint) { scheduleAutoCalculate() }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .alert(EconomyLocale.isSwedish ? "Kunde inte beräkna" : "Could not calculate", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
    }
    
    // MARK: - Underlag
    
    private var basisIsOK: Bool {
        memberSalary > 0 && !settings.kommun.isEmpty
    }

    private var basisText: String {
        let currency = Locale.current.currencySymbol ?? "kr"
        // When the SGI is based on full-time income, say so explicitly —
        // the amount shown is then not the actual part-time pay.
        let basisAmount = usesFullTimeSGIBasis ? sgiBasis : memberSalary
        let basisLabel = usesFullTimeSGIBasis
            ? (EconomyLocale.isSwedish ? "SGI: heltidsinkomst " : "SGI: full-time income ")
            : ""
        if memberSalary <= 0 {
            return EconomyLocale.isSwedish
                ? "Ange lön i fliken Lön"
                : "Enter a salary in the Salary tab to calculate"
        }
        if settings.kommun.isEmpty {
            return EconomyLocale.isSwedish ? "Välj kommun i Inställningar" : "Choose a municipality in Settings"
        }
        if plans.isEmpty {
            return store.isPro
                ? (EconomyLocale.isSwedish
                    ? "Beräknas på \(basisLabel)\(kr(basisAmount)) \(currency)/mån · kolumn \(settings.kolumn) · år \(settings.år) · inga dagar planerade (7 dagar/vecka, 100 % används)"
                    : "Based on \(basisLabel)\(kr(basisAmount)) \(currency)/month · column \(settings.kolumn) · year \(settings.år) · no days planned (7 days/week, 100 % used)")
                : (EconomyLocale.isSwedish
                    ? "Beräknas på \(basisLabel)\(kr(basisAmount)) \(currency)/mån · kolumn \(settings.kolumn) · år \(settings.år) · kalender låst (7 dagar/vecka, 100 % används)"
                    : "Based on \(basisLabel)\(kr(basisAmount)) \(currency)/month · column \(settings.kolumn) · year \(settings.år) · calendar locked (7 days/week, 100 % used)")
        }
        return EconomyLocale.isSwedish
            ? "Beräknas på \(basisLabel)\(kr(basisAmount)) \(currency)/mån · kolumn \(settings.kolumn) · år \(settings.år) · \(daysPerWeek) dagar/vecka · \(uttag) % uttag (från kalendern)"
            : "Based on \(basisLabel)\(kr(basisAmount)) \(currency)/month · column \(settings.kolumn) · year \(settings.år) · \(daysPerWeek) days/week · \(uttag) % coverage (from the calendar)"
    }
    
    // MARK: - Resultat
    
    private var results: some View {
        VStack(alignment: .leading, spacing: 12) {
            if isStale {
                Label(EconomyLocale.isSwedish
                       ? (isCalculating ? "Uppdaterar resultatet…" : "Resultatet är inte uppdaterat — kunde inte beräkna med nya värden")
                       : (isCalculating ? "Updating the result…" : "The result is out of date — could not recalculate with the new values"),
                      systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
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
            
            if store.isPro {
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
            } else {
                // Without the Pro calendar, the pattern is only an assumed
                // 7 days/week at 100%. Do not present it as the user's pattern.
                Text(EconomyLocale.isSwedish
                     ? "Dagslön \(kr(dagslön)) kr"
                     : "Daily rate \(kr(dagslön)) \(Locale.current.currencySymbol ?? "kr")")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Divider()

            // Utöver de 390 dagarna på sjukpenningnivå finns 90 dagar på
            // lägstanivå (45 per förälder, 250 kr/dag) — SFS 2010:110 2 kap. 19 §.
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "info.circle")
                Text(EconomyLocale.isSwedish
                     ? "Dessutom finns 90 dagar på lägstanivå (45 per förälder, 250 kr/dag före skatt) utöver de 195 dagarna här."
                     : "Plus 90 days at the minimum level (45 per parent, 250 kr/day before tax) beyond the 195 days here.")
                Spacer()
            }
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
        PlanningCalendar(dagslön: isCalculated ? dagslön : nil,
                         memberID: selectedMember?.id,
                         onPlanChanged: { planRevision += 1 })
    }
    
    // MARK: - Åtgärder
    
    /// Auto-calculate (debounced) whenever the inputs or the calendar plan
    /// change. Only runs when the basis is usable, so typing a salary or
    /// tapping days never errors — the result just appears when ready.
    /// Runs even while a calculation is in flight: the in-flight call
    /// re-schedules once it finishes if the inputs moved under it.
    private func scheduleAutoCalculate() {
        calcTask?.cancel()
        calculationGeneration += 1
        let generation = calculationGeneration
        guard basisIsOK else {
            isCalculating = false
            return
        }
        calcTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled, calculationGeneration == generation else { return }
            await beräkna(generation: generation)
        }
    }

    @MainActor
    private func beräkna(generation: Int) async {
        if memberSalary <= 0 {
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
        
        defer { onApiStatusChange() }
        isCalculating = true
        let fingerprintAtStart = currentFingerprint
        // Capture every input used by the request. A later response must not
        // be applied to different salary, member, tax, or calendar inputs.
        let memberAtStart = selectedMember
        let salary = memberSalary
        let basis = sgiBasis
        let kommun = settings.kommun
        let churchTax = settings.kyrka(forMemberID: memberAtStart?.id)
        let column = settings.kolumn
        let year = settings.år

        do {
            let (tabellnr, _, _, _, _) = try await skatteverket.getSkattetabell(
                kommun: kommun, kyrka: churchTax, år: year)
            guard !Task.isCancelled, calculationGeneration == generation,
                  currentFingerprint == fingerprintAtStart else { return }
            // Föräldrapenningen (dagpenning) beräknas på SGI — heltidslön
            // när SGI skyddats på heltidnivå, annars deltidsinkomsten.
            let skattSGI = try await skatteverket.getSkattFromKolumn(
                tabell: tabellnr, lön: basis, år: year, kolumn: column)
            guard !Task.isCancelled, calculationGeneration == generation,
                  currentFingerprint == fingerprintAtStart else { return }
            // Use the effective rate from this kommun's tax table — not a
            // flat 30 % — for the dagpenning (SFS 2010:110 2 kap. 22 §).
            let effectiveRate = basis > 0 ? Double(skattSGI) / Double(basis) * 100 : 30.0
            let dagslönRate = try await fkassa.getUtbetalning(
                lön: basis, år: year, skattesats: effectiveRate)
            guard !Task.isCancelled, calculationGeneration == generation,
                  currentFingerprint == fingerprintAtStart else { return }
            // Nettolön visas på den faktiska (deltids)lönen.
            let skatt = try await skatteverket.getSkattFromKolumn(
                tabell: tabellnr, lön: salary, år: year, kolumn: column)
            guard !Task.isCancelled, calculationGeneration == generation,
                  currentFingerprint == fingerprintAtStart else { return }

            netto = salary - skatt
            dagslön = dagslönRate
            lastTaxRate = effectiveRate / 100
            isCalculated = true
            calculatedFingerprint = fingerprintAtStart
            let monthly = mönsterPerMånad
            // Share the computed monthly parental benefit with the other tabs.
            // Upsert by member: calculating for one parent must not wipe
            // the other parent's benefit. Without a selected member there
            // is no person to attach it to, so only the aggregate updates.
            EconomyStore.shared.update {
                if let member = memberAtStart {
                    $0.upsertParentalBenefit(id: member.id, name: member.name, monthly: monthly)
                } else {
                    $0.parentalLeaveMonthly = monthly
                }
            }
            isCalculating = false
        } catch {
            guard !Task.isCancelled, calculationGeneration == generation,
                  currentFingerprint == fingerprintAtStart else { return }
            if let apiError = error as? PublicAPIError,
               apiError == .invalidResponse("Reference-data sharing has not been allowed") {
                errorMessage = EconomyLocale.isSwedish
                    ? "Aktivera delning av kommun och år i Inställningar för att hämta nya data. Sparad data används om den finns."
                    : "Enable sharing municipality and year in Settings to fetch new data. Saved data is used if available."
            } else {
                errorMessage = EconomyLocale.isSwedish
                    ? "Kunde inte nå de offentliga API:erna. Kontrollera din uppkoppling och försök igen."
                    : "Could not reach the public APIs. Check your connection and try again."
            }
            showError = true
            isCalculating = false
        }
        // If an input changed without its normal onChange callback, start a
        // fresh calculation instead of leaving a stale result behind.
        if calculationGeneration == generation && currentFingerprint != fingerprintAtStart && basisIsOK {
            scheduleAutoCalculate()
        }
    }
    
    private func reset() {
        calcTask?.cancel()
        calculationGeneration += 1
        // Rensar resultatet och kalenderns planerade dagar – lönen påverkas inte
        netto = 0
        dagslön = 0
        isCalculating = false
        isCalculated = false
        calculatedFingerprint = ""
        planRevision += 1
        setPlannedDays("")
        // Reset only the selected person's benefit; other people's plans
        // (and benefits) are untouched. With no member selected there is no
        // person to scope to, so clear every benefit — otherwise a benefit
        // left behind by a deleted member could never be removed.
        EconomyStore.shared.update {
            if let member = self.selectedMember {
                $0.removeParentalBenefit(id: member.id)
            } else {
                $0.parentalLeaveByPerson.removeAll()
                $0.parentalLeaveMonthly = nil
            }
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
