#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import Combine
#if os(iOS)
import SlidingRuler
#endif
import SkuldfriCore

struct PercentSlidingRuler: View {
    @Binding var value: Double
    private let onEditingChanged: (Bool) -> Void

    private var formatter: NumberFormatter {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 2
        return f
    }

    init(value: Binding<Double>, onEditingChanged: @escaping (Bool) -> Void = { _ in }) {
        self._value = value
        self.onEditingChanged = onEditingChanged
    }

    var body: some View {
        // Step 0.1 with 10 fractions gives 0.01 resolution, matching the
        // two decimals shown for interest rates.
        #if os(iOS)
        SlidingRuler(value: $value,
                     in: 0...15.0,
                     step: 0.1,
                     tick: .fraction,
                     onEditingChanged: onEditingChanged,
                     formatter: formatter).mask(
                        LinearGradient(gradient: Gradient(colors: [Color.black.opacity(0), Color.black, Color.black,Color.black, Color.black, Color.black, Color.black.opacity(0)]), startPoint: .leading, endPoint: .trailing)
                     )
        #else
        // macOS fallback (SlidingRuler is iOS-only); only used so `swift test` builds.
        Slider(value: $value, in: 0...15.0, step: 0.01)
        #endif
    }
}

/// Signed percentage-point delta ruler for the interest simulator:
/// -3...3 with 0.01 resolution (step 0.1, 10 fractions).
struct DeltaSlidingRuler: View {
    @Binding var value: Double

    private var formatter: NumberFormatter {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 2
        return f
    }

    var body: some View {
        #if os(iOS)
        SlidingRuler(value: $value,
                     in: -3...3,
                     step: 0.1,
                     tick: .fraction,
                     formatter: formatter).mask(
                        LinearGradient(gradient: Gradient(colors: [Color.black.opacity(0), Color.black, Color.black,Color.black, Color.black, Color.black, Color.black.opacity(0)]), startPoint: .leading, endPoint: .trailing)
                     )
        #else
        // macOS fallback (SlidingRuler is iOS-only); only used so `swift test` builds.
        Slider(value: $value, in: -3...3, step: 0.01)
        #endif
    }
}

struct LoanEditor: View {
    @Binding var loan: Loan
    
    @Environment(\.dismiss) private var dismiss
    @State private var isPickingSymbol = false
    @State private var isShowingPopover = false
    /// Years the interest ruler edits. Empty = "Alla år" (the base
    /// rate used for every year without an override). One year edits
    /// live; several years stage a rate on the ruler that is written
    /// to all of them with "Tillämpa".
    @State private var selectedInterestYears: Set<Int> = []
    @State private var pendingApplyRate: Double = 0
    /// Value staged while the interest ruler is being dragged. Drag
    /// ticks only update this local state, so the published `loan`
    /// (and the whole list/schedule behind it) does not re-render on
    /// every tick; the value is written through on drag end.
    @State private var stagedInterestRate: Double?
    /// Selection the staged value belongs to, captured at drag start.
    @State private var stagedInterestSelection: Set<Int>?
    /// Interest simulator: percentage-point delta applied on top of
    /// every saved rate for preview only. Never writes to `loan`.
    @State private var simDelta: Double = 0
    @State private var showPaywall = false
    @ObservedObject private var store = StoreManager.shared
    @ObservedObject private var economy = EconomyStoreModel()

    private var preparedExtraMonthly: Int? {
        guard let suggestion = economy.values.pendingAmortizationSuggestion else { return nil }
        return suggestion.extraMonthly ?? suggestion.impact?.extraMonthly
    }

    private var extraAmortizationBinding: Binding<Double> {
        Binding(
            get: { loan.extraAmortization },
            set: {
                let amount = max(0, $0)
                if amount == 0 {
                    loan.clearExtraAmortization()
                } else {
                    loan.extraAmortization = amount
                    if loan.extraAmortizationStartYear == nil {
                        loan.extraAmortizationStartYear = loanReferenceYear
                    }
                }
            }
        )
    }

    private var payoffSavingText: String? {
        let months = loan.monthsSavedByExtraAmortization
        guard months > 0 else { return nil }
        if EconomyLocale.isSwedish {
            return "Lånet betalas av \(months) mån tidigare."
        }
        return "The loan is paid off \(months) \(months == 1 ? "month" : "months") earlier."
    }

    private var validInterestYears: [Int] {
        guard loan.years > 0 else { return [] }
        return Array(loan.startYear...(loan.startYear + loan.years - 1))
    }

    /// Month name in the app's language (not the device locale), so it
    /// always matches the Swedish/English labels around it.
    private func monthName(_ month: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: EconomyLocale.isSwedish ? "sv_SE" : "en_US")
        return formatter.monthSymbols[month - 1]
    }

    private var sortedOverrideYears: [Int] {
        loan.interestByYear.keys.sorted()
    }

    private var selectedInterestRate: Double {
        if selectedInterestYears.count == 1, let year = selectedInterestYears.first {
            return loan.interestByYear[year] ?? loan.interest
        }
        if selectedInterestYears.count > 1 { return pendingApplyRate }
        return loan.interest
    }

    /// Ruler binding: drag ticks only stage the value locally (see
    /// `stagedInterestRate`); the write-through happens in
    /// `commitStagedInterest()` on drag end.
    private var selectedInterestRateBinding: Binding<Double> {
        Binding(
            get: { self.stagedInterestRate ?? self.selectedInterestRate },
            set: { newValue in self.stagedInterestRate = newValue }
        )
    }

    /// Writes a rate through to the loan: no selection ("Alla år")
    /// writes the base rate; one year creates/updates its override
    /// (seeded from the base rate so picking a year never jumps the
    /// value); several years only stage `pendingApplyRate` until
    /// "Tillämpa".
    private func writeInterestRate(_ newValue: Double) {
        if selectedInterestYears.count == 1, let year = selectedInterestYears.first {
            loan.interestByYear[year] = newValue
        } else if selectedInterestYears.isEmpty {
            loan.interest = newValue
        } else {
            pendingApplyRate = newValue
        }
    }

    private func beginInterestDrag() {
        stagedInterestSelection = selectedInterestYears
        // Keep any uncommitted staged value instead of discarding it
        // (e.g. a flick interrupted by a touch).
        if stagedInterestRate == nil {
            stagedInterestRate = selectedInterestRate
        }
    }

    private func endInterestDrag() {
        // SlidingRuler may snap *after* reporting the drag end, so
        // defer the write until the snap has landed in the staged
        // value.
        DispatchQueue.main.async { self.commitStagedInterest() }
    }

    /// Flushes a staged drag value into the loan. Idempotent; safe
    /// to call from selection changes and on disappearance, which
    /// cover drag-end paths that never report an editing change.
    private func commitStagedInterest() {
        guard let staged = stagedInterestRate,
              stagedInterestSelection == selectedInterestYears else { return }
        stagedInterestRate = nil
        stagedInterestSelection = nil
        writeInterestRate(staged)
    }

    private func toggleInterestYear(_ year: Int) {
        commitStagedInterest()
        if selectedInterestYears.contains(year) {
            selectedInterestYears.remove(year)
        } else {
            // Seed the staged rate from the year being added so
            // switching to multi-select never jumps the ruler.
            if !selectedInterestYears.isEmpty {
                pendingApplyRate = loan.interestByYear[year] ?? loan.interest
            }
            selectedInterestYears.insert(year)
        }
    }

    private func applyPendingRateToSelectedYears() {
        commitStagedInterest()
        for year in selectedInterestYears {
            loan.interestByYear[year] = pendingApplyRate
        }
    }

    /// Copy of the loan with `simDelta` added to the base rate and
    /// every per-year override (clamped at 0). Used only to preview
    /// what a rate change would cost.
    private var simulatedLoan: Loan {
        var copy = loan
        copy.interest = max(0, loan.interest + simDelta)
        copy.interestByYear = loan.interestByYear.mapValues { max(0, $0 + simDelta) }
        return copy
    }

    private var simMonthlyDiff: Double { simulatedLoan.firstMonthly - loan.firstMonthly }
    private var simTotalInterestDiff: Double { simulatedLoan.totalInterestCost - loan.totalInterestCost }

    /// "-1 200 kr" / "+1 200 kr" — always signed, no decimals.
    private func signedCurrency(_ amount: Double) -> String {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.maximumFractionDigits = 0
        f.currencySymbol = Locale.current.currencySymbol ?? "kr"
        let s = f.string(from: NSNumber(value: amount)) ?? "0"
        return amount > 0 ? "+" + s : s
    }
    private let step = 1
    private let range = 1...50
    
    private let rangeInterest = 0.1...15.0
    private let stepInterest = 0.05
    
    var body: some View {
        List {
            if let preparedExtraMonthly, preparedExtraMonthly > 0 {
                Section(header: Text(EconomyLocale.isSwedish ? "Förslag från tipset" : "Tip suggestion")) {
                    Text(EconomyLocale.isSwedish
                         ? "Extra amortering: \(EconomyLocale.kr(preparedExtraMonthly)) kr/mån"
                         : "Extra mortgage payment: \(EconomyLocale.kr(preparedExtraMonthly)) kr/month")
                    Button(EconomyLocale.isSwedish ? "Använd förslaget" : "Apply suggestion") {
                        loan.extraAmortization = Double(preparedExtraMonthly)
                        loan.extraAmortizationStartYear = loanReferenceYear
                        economy.dismissAmortizationTip()
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("loan-apply-tip")
                }
            }
            HStack {
                Button {
                    isPickingSymbol.toggle()
                } label: {
                    Image(systemName: loan.symbol)
                        .imageScale(.large)
                        .foregroundColor(Color(loan.color))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 5)
                .padding(.vertical, 10)
                
                TextField(EconomyLocale.isSwedish ? "Typ av lån" : "Name of loan", text: $loan.title)
                    .font(.title2)
                VStack{
                    // Keep amount + suffix on one line: the currency
                    // format appends "kr", and letting "/ mån" wrap
                    // grows the row's height while the ruler changes
                    // the amount, making the view jump. The amount
                    // gets layout priority over the title field so
                    // it shrinks instead of clipping with "…".
                    HStack {
                        Text(loan.monthlyAtYear(year: 0), format:
                                .currency(code: Locale.current.currency?.identifier ?? "USD").precision(.fractionLength(0))).bold().lineLimit(1).minimumScaleFactor(0.7)
                        Text(EconomyLocale.isSwedish ? "/ mån" : " / month").font(.footnote).bold().offset(x:-5).lineLimit(1)
                    }
                    if EconomyLocale.isSwedish {
                        Text(loan.annuitet ? "varje månad" : loan.start == 0 ? "första månaden" : "denna månad").font(.footnote)
                    }
                    else {
                        Text(loan.annuitet ? "each month" : loan.start == 0 ? "first month" : "this month").font(.footnote)
                    }
                }.layoutPriority(1)
                
            }
            .padding(.top, 5)
            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
            
            HStack {
                TextField(EconomyLocale.isSwedish ? "Lånets storlek" : "Size of loan", value: $loan.size, format: .number.precision(.fractionLength(0)))
                    .bold().font(.title2)
                    #if canImport(UIKit)
                    .keyboardType(.numbersAndPunctuation)
                    #endif
                Text(Locale.current.currencySymbol ?? "kr").bold()
            }.padding(5)
                .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
            
            /*
             Stepper(value: $loan.interest, in: rangeInterest, step: stepInterest) {
             Text(String(format: "%.2f %%", loan.interest)).bold().font(.title2)
             }.padding(5)
             */
            // Interest simulator: preview what a rate change costs
            // without touching any saved rate. The base rate itself
            // is edited below in "Ränta per år" (Alla år).
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(EconomyLocale.isSwedish ? "Simulera ränteändring" : "Simulate rate change").font(.footnote).foregroundStyle(.secondary)
                    Spacer()
                    if simDelta != 0 {
                        Button(EconomyLocale.isSwedish ? "Återställ" : "Reset") { simDelta = 0 }
                            .font(.footnote)
                    }
                }
                Text(String(format: "%+.2f %%", simDelta)).bold().font(.title2)
                DeltaSlidingRuler(value: $simDelta)
                if simDelta != 0 {
                    VStack(spacing: 2) {
                        HStack {
                            Text(EconomyLocale.isSwedish ? "Månadskostnad (första månaden)" : "Monthly cost (first month)").font(.footnote).foregroundStyle(.secondary)
                            Spacer()
                            Text(loan.firstMonthly, format: .currency(code: Locale.current.currency?.identifier ?? "USD").precision(.fractionLength(0)))
                                .font(.footnote)
                            Text("→").font(.footnote).foregroundStyle(.secondary)
                            Text(simulatedLoan.firstMonthly, format: .currency(code: Locale.current.currency?.identifier ?? "USD").precision(.fractionLength(0))).bold().font(.footnote)
                            Text(signedCurrency(simMonthlyDiff))
                                .font(.footnote).bold()
                                .foregroundStyle(simMonthlyDiff > 0 ? .red : .green)
                        }
                        HStack {
                            Text(EconomyLocale.isSwedish ? "Total räntekostnad" : "Total interest cost").font(.footnote).foregroundStyle(.secondary)
                            Spacer()
                            Text(loan.totalInterestCost, format: .currency(code: Locale.current.currency?.identifier ?? "USD").precision(.fractionLength(0)))
                                .font(.footnote)
                            Text("→").font(.footnote).foregroundStyle(.secondary)
                            Text(simulatedLoan.totalInterestCost, format: .currency(code: Locale.current.currency?.identifier ?? "USD").precision(.fractionLength(0))).bold().font(.footnote)
                            Text(signedCurrency(simTotalInterestDiff))
                                .font(.footnote).bold()
                                .foregroundStyle(simTotalInterestDiff > 0 ? .red : .green)
                        }
                    }
                    .padding(.top, 4)
                    Text(EconomyLocale.isSwedish ? "Endrar inte de sparade räntorna." : "Doesn't change the saved rates.").font(.caption2).foregroundStyle(.tertiary)
                }
            }.padding(5)
            if store.isPro {
            Section(header: Text(EconomyLocale.isSwedish ? "Ränta per år" : "Interest per year").font(.footnote)) {
                // Tap one year to edit its rate live, or several years
                // and apply one rate to all of them. "Alla år" (default)
                // edits the base rate that every year without an
                // override falls back to.
                if !validInterestYears.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Button {
                                commitStagedInterest()
                                selectedInterestYears = []
                            } label: {
                                Text(EconomyLocale.isSwedish ? "Alla år" : "All years")
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(selectedInterestYears.isEmpty ? Color.accentColor : Color.gray.opacity(0.2))
                                    .foregroundStyle(selectedInterestYears.isEmpty ? .white : .primary)
                                    .clipShape(Capsule())
                            }.buttonStyle(.plain)
                            ForEach(validInterestYears, id: \.self) { year in
                                Button { toggleInterestYear(year) } label: {
                                    Text(String(year))
                                        .padding(.horizontal, 12).padding(.vertical, 6)
                                        .background(selectedInterestYears.contains(year) ? Color.accentColor : Color.gray.opacity(0.2))
                                        .foregroundStyle(selectedInterestYears.contains(year) ? .white : .primary)
                                        .clipShape(Capsule())
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                    HStack {
                        Button(EconomyLocale.isSwedish ? "Välj alla" : "Select all") {
                            commitStagedInterest()
                            selectedInterestYears = Set(validInterestYears)
                            pendingApplyRate = loan.interest
                        }
                        Spacer()
                        if !selectedInterestYears.isEmpty {
                            Button(EconomyLocale.isSwedish ? "Rensa" : "Clear") {
                                commitStagedInterest()
                                selectedInterestYears = []
                            }
                        }
                    }.font(.footnote)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(selectedInterestYears.count == 1 ? String(selectedInterestYears.first!)
                            : selectedInterestYears.isEmpty ? (EconomyLocale.isSwedish ? "Alla år" : "All years")
                            : (EconomyLocale.isSwedish ? "\(selectedInterestYears.count) år valda" : "\(selectedInterestYears.count) years selected"))
                            .font(.footnote).foregroundStyle(.secondary)
                        Text(String(format: "%.2f %%", stagedInterestRate ?? selectedInterestRate)).bold().font(.title2)
                        PercentSlidingRuler(value: selectedInterestRateBinding, onEditingChanged: { editing in
                            if editing { beginInterestDrag() } else { endInterestDrag() }
                        })
                        if selectedInterestYears.count > 1 {
                            Button {
                                applyPendingRateToSelectedYears()
                            } label: {
                                Text(EconomyLocale.isSwedish
                                     ? String(format: "Tillämpa %.2f %% på \(selectedInterestYears.count) år", pendingApplyRate)
                                     : String(format: "Apply %.2f %% to \(selectedInterestYears.count) years", pendingApplyRate))
                                    .frame(maxWidth: .infinity)
                            }.buttonStyle(.borderedProminent)
                        }
                    }.padding(.vertical, 4)
                }
                ForEach(sortedOverrideYears, id: \.self) { year in
                    HStack {
                        Text(String(year))
                        Spacer()
                        Text(String(format: "%.2f %%", loan.interestByYear[year] ?? loan.interest)).bold()
                        Button(role: .destructive) {
                            commitStagedInterest()
                            loan.interestByYear.removeValue(forKey: year)
                            selectedInterestYears.remove(year)
                        } label: {
                            Image(systemName: "trash")
                        }
                    }
                }
            }
            } else {
                Section(header: Text(EconomyLocale.isSwedish ? "Ränta per år" : "Interest per year").font(.footnote)) {
                    Button {
                        showPaywall = true
                    } label: {
                        HStack {
                            Image(systemName: "lock.fill")
                            Text(EconomyLocale.isSwedish ? "Ränta per år är en Pro-funktion" : "Per-year interest is a Pro feature")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                    }
                }
            }
            VStack {
                Stepper(value: $loan.startYear, in: loanReferenceYear-49...loanReferenceYear+49, step: step) {
                    VStack(alignment: .leading) {
                        Text(EconomyLocale.isSwedish ? "Start:" : "Start:").font(.footnote)
                        Text(String(loan.startYear)).bold().font(.title2)
                    }
                }.padding(5)
                HStack {
                    Text(EconomyLocale.isSwedish ? "Startmånad:" : "Start month:")
                    Spacer()
                    // Empty picker label: the HStack label above is the only
                    // one shown (menu pickers render their label too, which
                    // used to print "Start month" twice).
                    Picker("", selection: $loan.startMonth) {
                        ForEach(1...12, id: \.self) { month in
                            Text(monthName(month)).tag(month)
                        }
                    }
                    .pickerStyle(.menu)
                    .accessibilityLabel("\(EconomyLocale.isSwedish ? "Startmånad" : "Start month"), \(monthName(loan.startMonth))")
                }.padding(5)
                Stepper(value: $loan.years, in: range, step: step) {
                    VStack(alignment: .leading) {
                        HStack(spacing: 4) {
                            Text(EconomyLocale.isSwedish ? "Löptid:" : "Term:").font(.footnote)
                            InfoButton(title: EconomyLocale.isSwedish ? "Bolån" : "Home loan",
                                       text: EconomyLocale.isSwedish ? "På ett bolån är avbetalningstiden oftast 50 år." : "On a home loan, the repayment period is usually 50 years.")
                        }
                        Text(String(format: EconomyLocale.isSwedish ? "%.1d år" : loan.years > 1 ? "%.1d years" : "%.1d year", loan.years)).bold().font(.title2)
                    }
                }.padding(5)
                HStack {
                    Text(EconomyLocale.isSwedish ? "Amortering:" : "Amortization:")
                    Text(String(format: EconomyLocale.isSwedish ? "%.0f kr/mån" : "%.0f kr/month", loan.mortgage / 12)
                    ).bold().font(.title2)
                        .frame(maxWidth: .infinity, alignment: .trailing).bold().padding(.trailing, 5)
                }.padding(5)
                HStack {
                    Text(EconomyLocale.isSwedish ? "Extra amortering:" : "Extra amortization:")
                    TextField("0", value: extraAmortizationBinding, format: .number.precision(.fractionLength(0)))
                        .multilineTextAlignment(.trailing)
                        #if canImport(UIKit)
                        .keyboardType(.numbersAndPunctuation)
                        #endif
                        .accessibilityIdentifier("loan-extra-amortization")
                    Text(EconomyLocale.isSwedish ? "kr/mån" : "kr/month")
                }.padding(5)
                if loan.extraAmortization > 0 {
                    HStack {
                        Spacer()
                        Button(EconomyLocale.isSwedish ? "Ta bort" : "Remove") {
                            loan.clearExtraAmortization()
                        }
                        .font(.footnote)
                        .accessibilityLabel(EconomyLocale.isSwedish ? "Ta bort extra amortering" : "Remove extra amortization")
                        .accessibilityIdentifier("loan-remove-extra-amortization")
                    }
                    .padding(.horizontal, 5)
                }
                if let payoffSavingText {
                    Text(payoffSavingText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("loan-payoff-saving")
                }
                if !loan.mortgageFraction.isNaN {
                    HStack {
                        HStack(spacing: 4) {
                            Text(EconomyLocale.isSwedish ? "Amorteringsgrad:" : "Amortization rate:")
                            InfoButton(title: EconomyLocale.isSwedish ? "Amorteringsgrad" : "Amortization rate",
                                       text: EconomyLocale.isSwedish ? "Amorteringsgrad är den procentuella årliga amorteringen av ursprungssumman. Amorterar du mindre än 2 % innebär det i praktiken att du inte kommer betala tillbaka ditt lån inom 50 år, och därmed har en restskuld." : "Amortization rate is the annual amortization as a percentage of the original principal. If you amortize less than 2%, you will in practice not repay the loan within 50 years, and thus end up with a balloon payment.")
                        }
                        Text(String(format: "%.1f %%", 100.0 * loan.mortgageFraction)
                        ).bold().font(.title2)
                            .frame(maxWidth: .infinity, alignment: .trailing).bold().padding(.trailing, 5)
                    }.padding(5)
                }   
                
            }
            //Toggle(isOn: $loan.annuitet) { Text("Annuitetslån").bold() }.toggleStyle(.switch).padding(5)
            if loan.includeDownPayment {
                VStack {
                    HStack {
                        Text(EconomyLocale.isSwedish ? "Handpenning:" : "Down payment:")
                        Text(Double(loan.downPayment) / 100.0 * Double(loan.amount), format: .currency(code: Locale.current.currency?.identifier ?? "USD").precision(.fractionLength(0))).bold().frame(maxWidth: .infinity, alignment: .trailing).font(.title2)
                    }.padding(5)
                    Picker(selection: $loan.downPayment, label: Text("")) {
                        Text("10%").tag(10)
                        Text("15%").tag(15)
                        Text("20%").tag(20)
                        Text("25%").tag(25)
                        Text("50%").tag(50)
                    }.pickerStyle(.segmented)
                }
            }
            
            if loan.includeRest {
                VStack {
                    HStack {
                        Text(EconomyLocale.isSwedish ? "Restskuld:" : "Balloon payment:")
                        Text(Double(loan.restOwed), format: .number).bold().frame(maxWidth: .infinity, alignment: .trailing).font(.title2)
                        Text(Locale.current.currencySymbol ?? "kr").bold()
                    }.padding(.vertical, 5)
                    Picker(selection: $loan.restPercent, label: Text("")) {
                        Text("50%").tag(50)
                        Text("60%").tag(60)
                        Text("70%").tag(70)
                        Text("80%").tag(80)
                        Text("90%").tag(90)
                        Text("100%").tag(100)
                    }.pickerStyle(.segmented)
                }
            }
            
            VStack {
                HStack{
                    HStack(spacing: 4) {
                        Text(EconomyLocale.isSwedish ? "Annuitetslån" : "Fixed-rate mortgage").padding(3)
                        InfoButton(title: EconomyLocale.isSwedish ? "Annuitetslån?" : "Fixed-rate?",
                                   text: EconomyLocale.isSwedish ? "Ett annuitetslån ger dig samma kostnad varje månad till en högre total kostnad." : "A fixed-rate mortgage gives you the convenience of having the same monthly cost at the price of a larger total cost.")
                    }
                    Spacer()
                    
                    Button {
                        loan.annuitet.toggle()
                    } label: {
                        Image(systemName: loan.annuitet ? "checkmark.circle.fill" : "circle").imageScale(.large)
                    }
                    .buttonStyle(.plain)
                }
                
                HStack{
                    Text(EconomyLocale.isSwedish ? "Handpenning" : "Down payment").padding(3)
                    Spacer()
                    Button {
                        loan.includeDownPayment.toggle()
                    } label: {
                        Image(systemName: loan.includeDownPayment ? "checkmark.circle.fill" : "circle").imageScale(.large)
                    }
                    .buttonStyle(.plain)
                }
                HStack{
                    HStack(spacing: 4) {
                        Text(EconomyLocale.isSwedish ? "Skatteavdrag" : "Tax deduction").padding(3)
                        InfoButton(title: EconomyLocale.isSwedish ? "Avdrag" : "Deduction",
                                   text: EconomyLocale.isSwedish ? "Du får skatteavdrag på 30% av betald ränta under året. Om du vill minska din månadskostnad måste du ansöka om jämkning." : "You get a tax deduction of 30% of interest paid during the year. To reduce your monthly cost you must apply for a tax assessment adjustment (jämkning).")
                    }
                        Spacer()
                        Button {
                            loan.deductible.toggle()
                        } label: {
                            Image(systemName: loan.deductible ? "checkmark.circle.fill" : "circle").imageScale(.large)
                        }
                        .buttonStyle(.plain)
                }
                // Balloon payments are mainly a Swedish thing, but show in both languages.
                do {
                    HStack{
                        HStack(spacing: 4) {
                            Text(EconomyLocale.isSwedish ? "Restskuld" : "Balloon payment").padding(3)
                            InfoButton(title: EconomyLocale.isSwedish ? "Restskuld?" : "Balloon payment?",
                                       text: EconomyLocale.isSwedish ? "Restskuld är vanligt vid ett billån för att erbjuda dig en lägre månadskostnad. Ofta är det ett krav på 20% handpenning." : "Balloon payments are common on car loans to offer a lower monthly cost. A 20% down payment is often required.")
                        }
                        Spacer()
                        Button {
                            loan.includeRest.toggle()
                        } label: {
                            Image(systemName: loan.includeRest ? "checkmark.circle.fill" : "circle").imageScale(.large)
                        }
                        .buttonStyle(.plain)
                    }
                }
                
            }
            
            HStack {
                Text(EconomyLocale.isSwedish ? "Total kostnad för lånet:" : "Cost of loan:").bold().padding(5).padding(.bottom, 10)
                Text(loan.totalInterestCost, format: .currency(code: Locale.current.currency?.identifier ?? "USD").precision(.fractionLength(0))
                    .grouping(.automatic)
                    .precision(.fractionLength(0))
                )
                .frame(maxWidth: .infinity, alignment: .trailing).bold().padding(5).padding(.bottom, 10)
            }
            
            Section(header: Text(EconomyLocale.isSwedish ? "Betalningsschema" : "Amortization schedule"),
                    content: {
                ForEach(loan.paybackSchedule) { bill in
                    BillRow(bill: bill)
                }
            })
            
        }.listRowSeparator(.hidden, edges: .all)
        .onDisappear { commitStagedInterest() }
        
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .sheet(isPresented: $isPickingSymbol) {
                SymbolPicker(loan: $loan)
            }
            .sheet(isPresented: $showPaywall) { PaywallView() }
        //PercentSlidingRuler(value: $loan.interest)
    }
}

struct LoanEditor_Previews: PreviewProvider {
    static var previews: some View {
        LoanEditor(loan: .constant(Loan(includeDownPayment: true)))
            .environmentObject(LoanData())
    }
}

#endif
