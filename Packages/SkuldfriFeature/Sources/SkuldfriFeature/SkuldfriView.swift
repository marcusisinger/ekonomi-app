#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Skuldfri module — loan amortization planner on top of LoanMath.
public struct SkuldfriView: View {
    @State private var amountText = "1 000 000"
    @State private var interestText = "2,0"
    @State private var yearsText = "25"
    @State private var annuitet = false

    public init() {}

    private var loan: Loan {
        var loan = Loan()
        loan.size = Int(amountText.replacingOccurrences(of: " ", with: "")) ?? 0
        loan.interest = Double(interestText.replacingOccurrences(of: ",", with: ".")) ?? 0
        loan.years = max(1, Int(yearsText) ?? 25)
        loan.annuitet = annuitet
        return loan
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Lån") {
                    TextField("Belopp (kr)", text: $amountText).keyboardType(.numberPad)
                    HStack {
                        TextField("Ränta (%)", text: $interestText).keyboardType(.decimalPad)
                        TextField("År", text: $yearsText).keyboardType(.numberPad)
                    }
                    Toggle("Annuitet (jämn avbetalning)", isOn: $annuitet)
                }

                Section("Sammanfattning") {
                    LabeledContent("Första månadsbelopp",
                                   value: String(format: "%.0f kr", loan.firstMonthly))
                    LabeledContent("Total räntekostnad",
                                   value: String(format: "%.0f kr", loan.totalInterestCost))
                    LabeledContent("Längd", value: "\(loan.years) år")
                }

                Section("Plan") {
                    ForEach(loan.paybackSchedule, id: \.year) { bill in
                        HStack {
                            Text("År \(bill.year + 1)")
                            Spacer()
                            VStack(alignment: .trailing) {
                                Text(String(format: "%.0f kr/mån", bill.due / 12.0))
                                Text("rest \(Int(bill.owed).formatted()) kr")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Skuldfri")
        }
    }
}

#endif