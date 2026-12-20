#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

struct CostRow: View {
    
    @ScaledMetric var imageWidth: CGFloat = 40
    let cost: Cost
    @Binding var year: Double
    /// Shared net salary (monthly, after tax) for the "% of net salary" line; nil hides it.
    var netSalaryMonthly: Int? = nil
    
    
    var body: some View {
        HStack {
            Label {
                VStack(alignment: .leading, spacing: 15) {
                    HStack {
                        Text(cost.getMonthlyTotal(Int(round(year))), format:
                                .currency(code: Locale.current.currency?.identifier ?? "USD").precision(.fractionLength(0))).bold()
                        Text(EconomyLocale.isSwedish ? "/ mån" : " / month").font(.footnote).bold()
                        Spacer()
                        if EconomyLocale.isSwedish {
                            //Text("\(round(year), specifier: "%.0f")\([1,2,21,22,31,32,41,42].contains(Int(round(year))) ? ":a" : ":e") året").bold()
                            Text("år \(String(Int(round(year)) + loanReferenceYear))").bold()
                        }
                        else {
                            //Text("\(round(year), specifier: "%.0f")\([1,21,31,41].contains(Int(round(year))) ? ":st" : [2,22,32,42].contains(Int(round(year))) ? ":nd" : [3,23,33,43].contains(Int(round(year))) ? ":rd" : ":th") year").bold()
                            Text("year \(String(Int(round(year)) + loanReferenceYear))").bold()
                        }
                    }
                    Divider()
                    HStack {
                        Text(cost.getMonthlyInterest(Int(round(year))), format: .currency(code: Locale.current.currency?.identifier ?? "USD").precision(.fractionLength(0))).bold()
                        Text(EconomyLocale.isSwedish ? "/ mån" : " / month").font(.footnote).bold()
                        Text(EconomyLocale.isSwedish ? "i ränta" : "interest").font(.footnote)                        
                    }
                    HStack {
                        Text(cost.getMonthlyMortgage(Int(round(year))), format: .currency(code: Locale.current.currency?.identifier ?? "USD").precision(.fractionLength(0))).bold()
                        Text(EconomyLocale.isSwedish ? "/ mån" : " / month").font(.footnote).bold()
                        Text(EconomyLocale.isSwedish ? "i amortering" : "mortgage").font(.footnote)
                    }
                    if let netSalary = netSalaryMonthly, netSalary > 0,
                       cost.getMonthlyTotal(Int(round(year))) > 0 {
                        // Share of the monthly cost relative to the shared net salary;
                        // hidden when there is no loan payment to compare.
                        let percent = Int((cost.getMonthlyTotal(Int(round(year))) / Double(netSalary) * 100).rounded())
                        HStack(spacing: 4) {
                            Text("\(percent) %")
                                .font(.footnote).bold()
                            Text(EconomyLocale.isSwedish ? "av nettolön" : "of net salary")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if EconomyLocale.isSwedish { // Look up Deductible for US
                        Divider()
                        HStack {
                            Spacer()
                            Text(0.3*cost.getMonthlyInterest(Int(round(year)))*12, format: .number.precision(.fractionLength(0))).font(.footnote).bold()
                            Text("kr i skatteåterbäring").font(.footnote)
                            InfoButton(title: "Skatteåterbäring", body: "Detta belopp förutsätter att du har betalat räntan hela kalenderåret samt att du inte har någon kvarskatt.")
                        }
                    }
                }
            } icon: {
                /*Image(systemName: "gauge.medium")
                    .foregroundStyle(Color.accentColor)
                    .padding(.trailing, 15)*/
            }
            .labelStyle(CustomLabelStyle())
        }
    }
}

struct BalanceRow_Previews: PreviewProvider {
    static var previews: some View {
        CostRow(cost: Cost(bills: [Bill.example]), year: .constant(1.0))
    }
}

#endif
#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

struct BillRow: View {
    @Environment(\.dismiss) private var dismiss
    let bill: Bill
    
    var body: some View {
        VStack {
            HStack {
                Text(EconomyLocale.isSwedish ? "År:" : "Year:").frame(maxWidth: .infinity, alignment: .leading)
                Text(String(bill.year + loanReferenceYear)).bold()
            }
            HStack {
                Text(EconomyLocale.isSwedish ? "Skuld:" : "Owed:").frame(maxWidth: .infinity, alignment: .leading)
                Text(bill.owed, format: .currency(code: Locale.current.currency?.identifier ?? "USD")
                    .grouping(.automatic)
                    .precision(.fractionLength(0))
                )
                .frame(maxWidth: .infinity, alignment: .trailing).bold()            }
            HStack {
                Text(EconomyLocale.isSwedish ? "Betalt i år:" : "Paid annually").frame(maxWidth: .infinity, alignment: .leading)
                Text(bill.due, format: .currency(code: Locale.current.currency?.identifier ?? "USD")
                    .grouping(.automatic)
                    .precision(.fractionLength(0))
                )
                .frame(maxWidth: .infinity, alignment: .trailing).bold()
            }

            HStack {
                Text(EconomyLocale.isSwedish ? "Ränta / mån:" : "Monthly interest:").frame(maxWidth: .infinity, alignment: .leading)
                Text(bill.monthlyInterest, format: .currency(code: Locale.current.currency?.identifier ?? "USD")
                    .grouping(.automatic)
                    .precision(.fractionLength(0))
                )
                .frame(maxWidth: .infinity, alignment: .trailing).bold()
            }
            HStack {
                Text(EconomyLocale.isSwedish ? "Amortering / mån:" : "Monthly mortgage:").frame(maxWidth: .infinity, alignment: .leading)
                Text(bill.monthlyMortgage, format: .currency(code: Locale.current.currency?.identifier ?? "USD")
                    .grouping(.automatic)
                    .precision(.fractionLength(0))
                )
                .frame(maxWidth: .infinity, alignment: .trailing).bold()
            }

        }
    }
}

struct BillRow_Previews: PreviewProvider {
    static var previews: some View {
        BillRow(bill: Bill(owed: 10_000, due: 1000, year: 1, monthlyInterest: 100, monthlyMortgage: 400))
    }
}

#endif
#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

struct LoanRow: View {
    
    @ScaledMetric var imageWidth: CGFloat = 40
    
    let loan: Loan
    @Binding var year: Double
    
    var body: some View {
        HStack {
            Label {
                VStack(alignment: .leading, spacing: 5) {
                    Text(String(format:"%.2f %%", loan.interest))
                        .fontWeight(.bold)
                    
                    Text(EconomyLocale.isSwedish ? "\(loan.years) år" : loan.years < 2 ? "\(loan.years) year" : "\(loan.years) years")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: loan.symbol)
                    .foregroundStyle(Color(loan.color))
                    .padding(.trailing, 15)
            }
            .labelStyle(CustomLabelStyle())
            
        }
        .badge(Text(loan.owedAtYear(Int(year)), format: .currency(code: Locale.current.currency?.identifier ?? "USD").precision(.fractionLength(0))))
    }
}

struct CategoryRowSlim: View {
    
    @ScaledMetric var imageWidth: CGFloat = 40
    
    let loan: Loan
    
    var body: some View {
        HStack {
            Label {
                    Text(loan.title)
                        .fontWeight(.bold)
            } icon: {
                Image(systemName: loan.symbol)
                    .foregroundStyle(Color(loan.color))
                    .padding(.trailing, 15)
            }
            .labelStyle(CustomLabelStyle())
        }
        .badge( "\( Int(round(100.0*Double(abs(loan.interest))))) %")
    }
}

struct LoanRow_Previews: PreviewProvider {
    static var previews: some View {
        LoanRow(loan: Loan.example, year: .constant(1))
    }
}

#endif
#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

struct ColorOptions: Codable {
    static var all: [Color] = [
        .primary,
        .gray,
        .red,
        .orange,
        .yellow,
        .green,
        .mint,
        .cyan,
        .indigo,
        .purple,
        .pink,
        .brown
    ]
    
    static var `default` : Color = Color.primary
    
    static func random() -> Color {
        if let element = ColorOptions.all.randomElement() {
            return element
        } else {
            return .primary
        }
        
    }
}

// RGBAColor lives in LoanMath.swift (core), shared with the model.

extension Color {
    var r: CGFloat { UIColor(self).colorComponents.red }
    var g: CGFloat { UIColor(self).colorComponents.green }
    var b: CGFloat { UIColor(self).colorComponents.blue }
    var a: CGFloat { UIColor(self).colorComponents.alpha }
    
    var rgbaColor: RGBAColor {
        RGBAColor(r: self.r, g: self.g, b: self.b, a: self.a)
    }
    
    init(_ rgbaColor: RGBAColor) {
        self.init(red: rgbaColor.r, green: rgbaColor.g, blue: rgbaColor.b, opacity: rgbaColor.a)
    }
}

extension UIColor {
    var colorComponents: (red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        
        return (r, g, b, a)
    }
}

#endif
#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

struct CustomLabelStyle: LabelStyle {
    @ScaledMetric private var iconWidth: Double = 40
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 0) {
            configuration.icon
                .imageScale(.large)
                .frame(width: iconWidth)
            configuration.title
        }
    }
}

#endif
