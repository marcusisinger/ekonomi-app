#if canImport(SwiftUI)
import SwiftUI
#if canImport(AppKit)
import AppKit
#endif
import EconomyKit
import SkuldfriCore

struct CostRow: View {
    
    @ScaledMetric var imageWidth: CGFloat = 40
    let cost: Cost
    @Binding var year: Double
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
                    if EconomyLocale.isSwedish { // Look up Deductible for US
                        Divider()
                        HStack {
                            Spacer()
                            Text(0.3*cost.getMonthlyInterest(Int(round(year)))*12, format: .number.precision(.fractionLength(0))).font(.footnote).bold()
                            Text("kr i skatteåterbäring").font(.footnote)
                            InfoButton(title: "Skatteåterbäring", text: "Detta belopp förutsätter att du har betalat räntan hela kalenderåret samt att du inte har någon kvarskatt.")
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
    /// Debt at the first year in the list; drives the shrink bar.
    var firstOwed: Double? = nil

    private func kr(_ value: Double) -> String {
        value.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD")
            .grouping(.automatic).precision(.fractionLength(0)))
    }

    var body: some View {
        // One compact row per year instead of five stacked lines: year +
        // remaining debt on top, a shrink bar, then paid/interest/
        // amortization in two columns.
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(String(bill.year + loanReferenceYear)).bold()
                if let rate = bill.interestRate {
                    Text(rate.formatted(.number.precision(.fractionLength(2))) + " %")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(EconomyLocale.isSwedish ? "Skuld kvar" : "Debt left")
                    .font(.caption).foregroundStyle(.secondary)
                Text(kr(bill.owed)).bold()
            }
            if let firstOwed, firstOwed > 0 {
                ProgressView(value: max(0, min(1, bill.owed / firstOwed)))
                    .progressViewStyle(.linear)
                    .tint(.accentColor)
            }
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(EconomyLocale.isSwedish ? "Betalt i år" : "Paid this year")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(kr(bill.due)).bold()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(EconomyLocale.isSwedish ? "Ränta / mån" : "Interest / mo")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(kr(bill.monthlyInterest)).bold()
                }
            }
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(EconomyLocale.isSwedish ? "Amortering / mån" : "Amortization / mo")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(kr(bill.monthlyMortgage)).bold()
                }
                Spacer()
                Text(EconomyLocale.isSwedish
                     ? "\(Int((bill.monthlyInterest + bill.monthlyMortgage).rounded())) kr / mån totalt"
                     : "\(Int((bill.monthlyInterest + bill.monthlyMortgage).rounded())) kr / mo total")
                    .font(.caption).foregroundStyle(.secondary)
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
    /// Platform bridge: SwiftUI Color has no public component accessor, so
    /// go through UIKit on iOS and AppKit on macOS (needed for `swift test`).
    private var colorComponents: (red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        #if canImport(UIKit)
        return UIColor(self).colorComponents
        #elseif canImport(AppKit)
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? .white
        return (ns.redComponent, ns.greenComponent, ns.blueComponent, ns.alphaComponent)
        #else
        return (0, 0, 0, 1)
        #endif
    }

    var r: CGFloat { colorComponents.red }
    var g: CGFloat { colorComponents.green }
    var b: CGFloat { colorComponents.blue }
    var a: CGFloat { colorComponents.alpha }
    
    var rgbaColor: RGBAColor {
        RGBAColor(r: self.r, g: self.g, b: self.b, a: self.a)
    }
    
    init(_ rgbaColor: RGBAColor) {
        self.init(red: rgbaColor.r, green: rgbaColor.g, blue: rgbaColor.b, opacity: rgbaColor.a)
    }
}

#if canImport(UIKit)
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
