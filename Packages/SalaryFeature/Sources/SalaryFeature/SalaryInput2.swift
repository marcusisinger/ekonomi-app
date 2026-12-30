#if os(iOS)
import SwiftUI
import EconomyKit
import SlidingRuler
import CircularProgress

struct SalaryInput2 : View {
    private var skatteverket = Skatt()
    let settings: CalcSettings
    var skattekolumner: Skattekolumn?
    @State private var justAddedIncome = false
    @State private var justAddedWasUpdate = false
    @StateObject private var economy = EconomyStoreModel()
    @ObservedObject private var householdStore = HouseholdStore.shared
    /// The selected member already has an income row in the budget, so
    /// tapping the button updates that row instead of adding a new one.
    /// Salary stays a frozen snapshot either way — no live link.
    private var alreadyInBudget: Bool {
        guard let selectedMember else { return false }
        return economy.values.incomePersonIDs.contains(selectedMember.id)
    }
    /// The member comes from the shared top-bar pick (HouseholdStore).
    private var selectedMember: HouseholdMember? { householdStore.selectedMember }
    
    init(settings: CalcSettings, skattekolumner: Skattekolumn? = nil) {
        self.settings = settings
        self.skattekolumner = skattekolumner
    }
    
    /// The picked member's gross monthly salary (legacy shared value when no
    /// member is picked or the member has no own salary yet).
    private var memberSalary: Int {
        settings.salary(forMemberID: selectedMember?.id)
    }

    /// Optional full-time salary for the picked member (part-time helper).
    private var fullTimeSalary: Int? {
        settings.fullTimeSalary(forMemberID: selectedMember?.id)
    }

    /// Employment degree for the picked member. Defaults to 100% when
    /// no full-time salary has been established yet.
    private var employmentDegree: Int {
        CalcSettings.employmentDegree(monthly: memberSalary, fullTime: fullTimeSalary) ?? 100
    }

    /// Part-time helper: percentage chips, always visible. The monthly
    /// salary stays the source of truth for tax. Tapping a percentage
    /// establishes (or reuses) the full-time salary as the reference
    /// and rescales the monthly salary; the ruler edits the full-time
    /// salary once it exists, keeping the degree.
    private var fullTimeSection: some View {
        VStack(spacing: 8) {
            if let fullTime = fullTimeSalary, memberSalary != fullTime {
                fullTimeSummary
            }
            degreeChips
        }
        .padding(.vertical, 2)
    }

    // All amounts here are gross (brutto) — tax is calculated on top,
    // as with the salary ruler itself. The full-time figure lives in
    // the main gross stat above; this section headlines the actual
    // part-time gross instead. Only shown while part-time.
    private var fullTimeSummary: some View {
        HStack {
            Text(EconomyLocale.isSwedish ? "Deltid, brutto" : "Part-time, gross")
                .font(.footnote).foregroundStyle(.secondary)
            Spacer()
            Text("\(kr(memberSalary)) kr").font(.subheadline.weight(.semibold))
        }
    }

    // Any 5% step from 25 to 100, 100% first and descending — a
    // scrollable row, since 16 chips do not fit on one line.
    private var degreeChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(stride(from: 100, through: 25, by: -5)), id: \.self) { pct in
                    degreeChip(pct)
                }
            }
        }
    }

    // Separate branches keep the button styles concrete — a ternary
    // between .borderedProminent and .bordered has no common type.
    @ViewBuilder
    private func degreeChip(_ pct: Int) -> some View {
        if employmentDegree == pct {
            Button("\(pct) %") { setSalaryFromDegree(pct) }
                .buttonStyle(.borderedProminent)
        } else {
            Button("\(pct) %") { setSalaryFromDegree(pct) }
                .buttonStyle(.bordered)
        }
    }

    private func setSalaryFromDegree(_ pct: Int) {
        guard let id = selectedMember?.id else { return }
        if let fullTime = fullTimeSalary {
            if pct == 100 {
                // Back to full-time: restore the stored full-time salary
                // as the monthly salary, then drop the reference.
                settings.setSalary(fullTime, forMemberID: id)
                settings.setFullTimeSalary(nil, forMemberID: id)
            } else {
                settings.setSalary(Int(round(Double(fullTime) * Double(pct) / 100)),
                                   forMemberID: id)
            }
        } else if pct != 100, memberSalary > 0 {
            // First part-time pick: the current salary is the 100%
            // reference; store it, then rescale to the new degree.
            settings.setFullTimeSalary(memberSalary, forMemberID: id)
            settings.setSalary(Int(round(Double(memberSalary) * Double(pct) / 100)),
                               forMemberID: id)
        }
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

    private static let percentFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .percent
        f.maximumFractionDigits = 1
        f.locale = EconomyLocale.isSwedish ? Locale(identifier: "sv_SE") : Locale(identifier: "en_US")
        return f
    }()

    private func kr(_ value: Int) -> String { Self.krFormatter.string(from: NSNumber(value: value)) ?? "\(value)" }
    
    private var skatt: Int? {
        guard let kolumner = skattekolumner, memberSalary > 0 else { return nil }
        return (try? skatteverket.getSkatt(
            lön: roundedSalary, kolumn: settings.kolumn, skattekolumner: kolumner))
    }

    /// Match the Home view's rounded sections: each logical group gets the
    /// same background, corner radius, and outer spacing.
    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fontWeight(.bold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 8)
    }

    private func sectionCard<Content: View>(_ content: Content) -> some View {
        content
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
    }

    // Rulern har ett minimum (10 000) men lönen kan vara 0 (inte angiven).
    // Position 10 000 används då bara för att visa rulern; texten visar "–".
    // With a full-time salary set, the ruler edits it (and rescales the
    // monthly pay, keeping the degree); otherwise it edits the monthly
    // salary directly, as before.
    private var salaryBinding: Binding<Double> {
        Binding(
            get: {
                let value = fullTimeSalary ?? memberSalary
                return Double(value == 0 ? 10_000 : value)
            },
            set: {
                if fullTimeSalary != nil {
                    settings.setFullTimeSalary(Int($0), forMemberID: selectedMember?.id)
                } else {
                    settings.setSalary(Int($0), forMemberID: selectedMember?.id)
                }
            }
        )
    }
    
    var body: some View {
        @Bindable var settings = settings
        
        VStack {
            sectionHeading(EconomyLocale.isSwedish ? "Skatt" : "Tax")
            // Tax summary in one region: an outlined card with the ring
            // and table/column/year/church-tax details on top, and the
            // tax amount and effective rate as two separate stats below.
            // These details used to be split between a header line, the
            // ring, and the footnote.
            if let kolumner = skattekolumner {
                sectionCard(VStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 6) {
                        let tabellnrText = kolumner.results.first?.tabellnr ?? "--"
                        HStack(alignment: .center, spacing: 8) {
                            Text(settings.kommun).bold()
                            if let skatt {
                                Text(":").foregroundStyle(.secondary)
                                ZStack {
                                    Capsule()
                                        .fill(Color.secondary.opacity(0.12))
                                    CircularProgressView(
                                        count: skatt,
                                        total: roundedSalary,
                                        progress: roundedSalary > 0 ? Double(roundedSalary - skatt) / Double(roundedSalary) : 0,
                                        fill: LinearGradient(gradient: Gradient(colors: [.green, .green]), startPoint: .leading, endPoint: .trailing),
                                        lineWidth: 7,
                                        showText: false)
                                        .frame(width: 40, height: 40)
                                }
                                .frame(width: 48, height: 40)
                                Text(":").foregroundStyle(.secondary)
                            }
                            Text(EconomyLocale.isSwedish
                                 ? "tabell \(tabellnrText)"
                                 : "table \(tabellnrText)").bold()
                        }
                        Text(EconomyLocale.isSwedish
                             ? "Kolumn \(settings.kolumn) · år \(settings.år) · \(settings.kyrka(forMemberID: selectedMember?.id) ? "med" : "utan") kyrkoavgift"
                             : "Column \(settings.kolumn) · year \(settings.år) · \(settings.kyrka(forMemberID: selectedMember?.id) ? "with" : "without") church tax")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let skatt {
                        Divider()
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(EconomyLocale.isSwedish ? "Skatt" : "Tax")
                                    .font(.caption).foregroundStyle(.secondary)
                                Text("\(kr(skatt)) kr").font(.subheadline.weight(.semibold))
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(EconomyLocale.isSwedish ? "Effektiv skattesats" : "Effective tax rate")
                                    .font(.caption).foregroundStyle(.secondary)
                                let rate = roundedSalary > 0 ? Double(skatt) / Double(roundedSalary) : 0
                                Text(Self.percentFormatter.string(from: NSNumber(value: rate)) ?? "")
                                    .font(.subheadline.weight(.semibold))
                            }
                        }
                    }
                })
            } else {
                let hasKommun = !settings.kommun.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                Text(hasKommun
                     ? (EconomyLocale.isSwedish
                        ? "Skattdata för vald kommun saknas. Hämta igen i Inställningar."
                        : "Tax data for the selected municipality is missing. Fetch it again in Settings.")
                     : (EconomyLocale.isSwedish
                        ? "Välj kommun i Inställningar"
                        : "Choose a municipality in Settings"))
                .padding(.horizontal)
            }

            sectionHeading(EconomyLocale.isSwedish ? "Lön" : "Salary")
            sectionCard(VStack(spacing: 12) {
                HStack {
                VStack {
                    // Gross figure: full-time salary when set, otherwise
                    // the monthly salary. Net (after tax) is always based
                    // on the actual monthly pay.
                    Text(EconomyLocale.isSwedish
                         ? (fullTimeSalary != nil ? "Heltidslön" : "Månadslön")
                         : (fullTimeSalary != nil ? "Full-time salary" : "Monthly salary"))
                    // One line only: flexible width + shrink instead of
                    // wrapping "196 500 kr" across two lines.
                    Text(fullTimeSalary.map { "\(kr($0)) kr" }
                         ?? (memberSalary == 0 ? "–" : "\(kr(roundedSalary)) kr"))
                        .bold().font(.title)
                        .lineLimit(1).minimumScaleFactor(0.75)
                }.frame(maxWidth: .infinity).padding(.trailing, 10)
                
                if let skatt {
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
            .padding(.vertical, 4)
            if selectedMember != nil {
                fullTimeSection
            }
            // Add this salary as a decoupled household income in Budget:
            // the amount is snapshotted, so the ruler can move freely and
            // another income (e.g. a second earner) can be added next.
            // Re-tapping for a member who already has a row updates that
            // row in place by stable member ID, not by display name.
            Button {
                guard let skatt, roundedSalary > 0,
                      let householdID = householdStore.selectedHouseholdID,
                      let member = selectedMember else { return }
                let title = EconomyLocale.isSwedish ? "Lön — \(member.name)" : "Salary — \(member.name)"
                justAddedWasUpdate = alreadyInBudget
                EconomyStore.shared.enqueueIncomeSnapshot(
                    .init(amount: roundedSalary - skatt, title: title,
                          householdID: householdID, memberID: member.id))
                justAddedIncome = true
                Task { try? await Task.sleep(nanoseconds: 1_200_000_000); justAddedIncome = false }
            } label: {
                Label(justAddedIncome
                        ? (justAddedWasUpdate
                            ? (EconomyLocale.isSwedish ? "Uppdaterad i budget" : "Updated in budget")
                            : (EconomyLocale.isSwedish ? "Tillagd i budget" : "Added to budget"))
                        : (alreadyInBudget
                            ? (EconomyLocale.isSwedish ? "Uppdatera lön i budget" : "Update salary in budget")
                            : (EconomyLocale.isSwedish ? "Lägg till inkomst i budget" : "Add income to budget")),
                      systemImage: justAddedIncome ? "checkmark.circle.fill"
                                                   : (alreadyInBudget ? "pencil.circle" : "plus.circle"))
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 14).padding(.vertical, 8)
            }
                .buttonStyle(.bordered)
                .disabled(skatt == nil || roundedSalary <= 0 || selectedMember == nil || householdStore.selectedHouseholdID == nil)
            })

            if memberSalary > 0 {
                sectionHeading("Pension")
                PensionCard(settings: settings, salary: roundedSalary, year: settings.år)
            }

            // The calculation details (municipality, column, year,
            // church tax) now live in the tax summary above.
            Text(EconomyLocale.isSwedish
                 ? "Skattesatser hämtas från Skatteverkets offentliga API. Ändra kommun, kolumn och år i Inställningar."
                 : "Tax rates are fetched from Skatteverket's public API. Change municipality, column and year in Settings.")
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
