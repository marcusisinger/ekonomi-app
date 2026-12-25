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
    @State private var justAddedWasUpdate = false
    @State private var showingFullTimeEditor = false
    @State private var fullTimeDraft = ""
    @StateObject private var economy = EconomyStoreModel()
    @ObservedObject private var householdStore = HouseholdStore.shared
    /// The selected member already has an income row in the budget, so
    /// tapping the button updates that row instead of adding a new one.
    /// Salary stays a frozen snapshot either way — no live link.
    private var alreadyInBudget: Bool {
        guard let selectedMember else { return false }
        return economy.values.incomePersonNames.contains(selectedMember.name)
    }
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

    /// Optional full-time salary for the picked member (part-time helper).
    private var fullTimeSalary: Int? {
        settings.fullTimeSalary(forMemberID: selectedMember?.id)
    }

    private var employmentDegree: Int? {
        CalcSettings.employmentDegree(monthly: memberSalary, fullTime: fullTimeSalary)
    }

    private func saveFullTimeSalary() {
        guard let value = Int(fullTimeDraft.filter { $0.isNumber }), value > 0 else { return }
        settings.setFullTimeSalary(value, forMemberID: selectedMember?.id)
        showingFullTimeEditor = false
    }

    /// Part-time helper: shows the implied employment degree against an
    /// optional full-time salary, with quick-set chips. The monthly
    /// salary stays the source of truth for tax; the ruler edits the
    /// full-time salary and chips set the degree (rescaling monthly).
    private var fullTimeSection: some View {
        VStack(spacing: 8) {
            if fullTimeSalary != nil {
                fullTimeSummary
                degreeChips
                degreeCaption
            } else if showingFullTimeEditor {
                fullTimeEditor
            } else {
                addFullTimeButton
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 4)
    }

    // All amounts here are gross (brutto) — tax is calculated on top,
    // as with the salary ruler itself.
    private var fullTimeSummary: some View {
        HStack {
            Text(EconomyLocale.isSwedish ? "Heltidslön (brutto)" : "Full-time salary (gross)")
                .font(.footnote).foregroundStyle(.secondary)
            Spacer()
            Text("\(kr(fullTimeSalary ?? 0)) kr").font(.subheadline.weight(.semibold))
            Button {
                settings.setFullTimeSalary(nil, forMemberID: selectedMember?.id)
            } label: {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
            }
        }
    }

    // Any 5% step from 25 to 100 — a scrollable row, since 16 chips
    // do not fit on one line.
    private var degreeChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(stride(from: 25, through: 100, by: 5)), id: \.self) { pct in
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

    // The ruler and gross figure show the full-time salary, so the
    // actual part-time gross belongs here as a note.
    @ViewBuilder
    private var degreeCaption: some View {
        if let degree = employmentDegree {
            Text(EconomyLocale.isSwedish
                 ? "Deltid, brutto: \(kr(memberSalary)) kr · ≈ \(degree) % av heltidslönen"
                 : "Part-time, gross: \(kr(memberSalary)) kr · ≈ \(degree) % of full-time salary")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var fullTimeEditor: some View {
        HStack(spacing: 8) {
            TextField(EconomyLocale.isSwedish ? "Heltidslön, brutto (kr/mån)" : "Full-time salary, gross (kr/month)", text: $fullTimeDraft)
                .keyboardType(.numberPad)
                .textFieldStyle(.roundedBorder)
            Button(EconomyLocale.isSwedish ? "Spara" : "Save") { saveFullTimeSalary() }
                .buttonStyle(.borderedProminent)
        }
    }

    private var addFullTimeButton: some View {
        Button(EconomyLocale.isSwedish ? "Ange heltidslön" : "Set full-time salary") {
            fullTimeDraft = ""
            showingFullTimeEditor = true
        }
        .font(.footnote.weight(.semibold))
        .buttonStyle(.bordered)
    }

    private func setSalaryFromDegree(_ pct: Int) {
        guard let fullTime = fullTimeSalary else { return }
        settings.setSalary(Int(round(Double(fullTime) * Double(pct) / 100)),
                           forMemberID: selectedMember?.id)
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
    
    private var skatt: Int {
        guard let kolumner = skattekolumner, memberSalary > 0 else { return 0 }
        return skatteverket.getSkatt(lön: roundedSalary, kolumn: settings.kolumn, skattekolumner: kolumner)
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
            // Tax summary in one region: an outlined card with the ring
            // and table/column/year/church-tax details on top, and the
            // tax amount and effective rate as two separate stats below.
            // These details used to be split between a header line, the
            // ring, and the footnote.
            if let kolumner = skattekolumner {
                VStack(spacing: 10) {
                    HStack(spacing: 12) {
                        CircularProgressView(
                            count: skatt,
                            total: roundedSalary,
                            progress: roundedSalary > 0 ? Double(roundedSalary - skatt) / Double(roundedSalary) : 0,
                            fill: LinearGradient(gradient: Gradient(colors: [.green, .green]), startPoint: .leading, endPoint: .trailing),
                            lineWidth: 7,
                            showText: false).frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            let tabellnrText = kolumner.results.first?.tabellnr ?? "--"
                            Text(EconomyLocale.isSwedish
                                 ? "\(settings.kommun), tabell \(tabellnrText)"
                                 : "\(settings.kommun), table \(tabellnrText)").bold()
                            Text(EconomyLocale.isSwedish
                                 ? "Kolumn \(settings.kolumn) · år \(settings.år) · \(settings.kyrka ? "med" : "utan") kyrkoavgift"
                                 : "Column \(settings.kolumn) · year \(settings.år) · \(settings.kyrka ? "with" : "without") church tax")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if memberSalary > 0 {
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
                                Text(Self.percentFormatter.string(from: NSNumber(value: Double(skatt) / Double(roundedSalary))) ?? "")
                                    .font(.subheadline.weight(.semibold))
                            }
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.secondary.opacity(0.25), lineWidth: 1))
                .padding(.horizontal)
            } else {
                Text(EconomyLocale.isSwedish ? "Välj kommun i Inställningar" : "Choose a municipality in Settings")
                    .padding(.horizontal)
            }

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
            if selectedMember != nil {
                fullTimeSection
            }
            // Add this salary as a decoupled household income in Budget:
            // the amount is snapshotted, so the ruler can move freely and
            // another income (e.g. a second earner) can be added next.
            // Re-tapping for a member who already has a row updates that
            // row in place (mergingSnapshot matches by person name).
            Button {
                guard skattekolumner != nil, memberSalary > 0 else { return }
                let title = selectedMember.map {
                    EconomyLocale.isSwedish ? "Lön — \($0.name)" : "Salary — \($0.name)"
                } ?? (EconomyLocale.isSwedish ? "Lön" : "Salary")
                justAddedWasUpdate = alreadyInBudget
                EconomyStore.shared.enqueueIncomeSnapshot(
                    .init(amount: roundedSalary - skatt, title: title))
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
            .disabled(skattekolumner == nil || memberSalary <= 0)
            .padding(.bottom, 12)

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
