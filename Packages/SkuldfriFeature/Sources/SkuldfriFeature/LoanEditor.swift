#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import TipKit
import Combine
import SlidingRuler

struct PercentSlidingRuler: View {
    @Binding var value: Double
    
    private var formatter: NumberFormatter {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 2
        return f
    }
    
    var body: some View {
        SlidingRuler(value: $value,
                     in: 0...15.0,
                     step: 1,
                     tick: .fraction,
                     formatter: formatter).mask(
                        LinearGradient(gradient: Gradient(colors: [Color.black.opacity(0), Color.black, Color.black,Color.black, Color.black, Color.black, Color.black.opacity(0)]), startPoint: .leading, endPoint: .trailing)
                     )
    }
}

struct LoanEditor: View {
    @Binding var loan: Loan
    
    @Environment(\.dismiss) private var dismiss
    @State private var isPickingSymbol = false
    @State private var isShowingPopover = false
    // Tips
    private let annuitetTip = AnnuitetTip()
    private let restTip = RestTip()
    private let stepperTip = StepperTip()
    private let yearTip = YearTip()
    private let taxTip = TaxTip()
    private let amortTip = AmorteringsTip()
    private let step = 1
    private let range = 1...50
    
    private let rangeInterest = 0.1...15.0
    private let stepInterest = 0.05
    
    var body: some View {
        List {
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
                    HStack {
                        Text(loan.monthlyAtYear(year: 0), format:
                                .currency(code: Locale.current.currency?.identifier ?? "USD").precision(.fractionLength(0))).bold()
                        Text(EconomyLocale.isSwedish ? "/ mån" : " / month").font(.footnote).bold().offset(x:-5)
                    }
                    if EconomyLocale.isSwedish {
                        Text(loan.annuitet ? "varje månad" : loan.start == 0 ? "första månaden" : "denna månad").font(.footnote)
                    }
                    else {
                        Text(loan.annuitet ? "each month" : loan.start == 0 ? "first month" : "this month").font(.footnote)
                    }
                }.frame(minWidth: 100)
                
            }
            .padding(.top, 5)
            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
            
            HStack {
                TextField(EconomyLocale.isSwedish ? "Lånets storlek" : "Size of loan", value: $loan.size, format: .number.precision(.fractionLength(0)))
                    .bold().font(.title2).keyboardType(.numbersAndPunctuation)
                Text(Locale.current.currencySymbol ?? "kr").bold()
            }.padding(5)
                .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
            
            /*
             Stepper(value: $loan.interest, in: rangeInterest, step: stepInterest) {
             Text(String(format: "%.2f %%", loan.interest)).bold().font(.title2)
             }.padding(5)
             */
            HStack {
                VStack(alignment: .leading) {
                    Text(EconomyLocale.isSwedish ? "Ränta" : "Interest").font(.footnote).multilineTextAlignment(/*@START_MENU_TOKEN@*/.leading/*@END_MENU_TOKEN@*/)
                    
                    Text(String(format: "%.2f %%", loan.interest)).bold().font(.title2)
                }.padding(5)
                
                PercentSlidingRuler(value: $loan.interest)
            }
            VStack {
                Stepper(value: $loan.startYear, in: loanReferenceYear-49...loanReferenceYear+49, step: step) {
                    VStack(alignment: .leading) {
                        Text(EconomyLocale.isSwedish ? "Start:" : "Start:").font(.footnote)
                        Text(String(loan.startYear)).bold().font(.title2)
                    }
                }.padding(5)
                Stepper(value: $loan.years, in: range, step: step) {
                    VStack(alignment: .leading) {
                        Text(EconomyLocale.isSwedish ? "Löptid:" : "Term:").font(.footnote).popoverTip(yearTip)
                        Text(String(format: EconomyLocale.isSwedish ? "%.1d år" : loan.years > 1 ? "%.1d years" : "%.1d year", loan.years)).bold().font(.title2)
                    }
                }.padding(5)
                HStack {
                    Text(EconomyLocale.isSwedish ? "Amortering:" : "Amortization:")
                    Text(String(format: EconomyLocale.isSwedish ? "%.0f kr/mån" : "%.0f kr/month", loan.mortgage / 12)
                    ).bold().font(.title2)
                        .frame(maxWidth: .infinity, alignment: .trailing).bold().padding(.trailing, 5)
                }.padding(5)
                if !loan.mortgageFraction.isNaN {
                    HStack {
                        Text(EconomyLocale.isSwedish ? "Amorteringsgrad:" : "Amortization rate:").popoverTip(amortTip)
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
                    Text(EconomyLocale.isSwedish ? "Annuitetslån" : "Fixed-rate mortgage").padding(3).popoverTip(annuitetTip)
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
                    Text(EconomyLocale.isSwedish ? "Skatteavdrag" : "Tax deduction").padding(3).popoverTip(taxTip)
                        Spacer()
                        Button {
                            loan.deductible.toggle()
                        } label: {
                            Image(systemName: loan.deductible ? "checkmark.circle.fill" : "circle").imageScale(.large)
                        }
                        .buttonStyle(.plain)
                    }
                }
                // Balloon payments are mainly a Swedish thing, but show in both languages.
                do {
                    HStack{
                        Text(EconomyLocale.isSwedish ? "Restskuld" : "Balloon payment").padding(3).popoverTip(restTip)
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
        
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .sheet(isPresented: $isPickingSymbol) {
                SymbolPicker(loan: $loan)
            }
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
