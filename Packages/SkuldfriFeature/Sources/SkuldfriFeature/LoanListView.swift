#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import SlidingRuler

enum Selection: Hashable {
    case loan(id: Loan.ID)
    case cost(id: Cost.ID)
}

let formatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.numberStyle = .currency
    formatter.groupingSize = 3
    formatter.groupingSeparator = " "
    formatter.zeroSymbol  = ""
    formatter.maximumFractionDigits = 0
    formatter.currencySymbol = "kr"
    return formatter
}()

struct InterestRate: Decodable {
    let date: String
    let value: Double
}

struct LoanList: View {
    @State private var columnVisibility =
    NavigationSplitViewVisibility.all
    //@ObservedObject var categoryData: CategoryData
    @ObservedObject var loanData: LoanData
    /// Shared economy store (net salary for the % line, surplus banner).
    @ObservedObject var economy: EconomyStoreModel
    @State private var isAddingNewLoan = false
    @State private var newLoan = Loan()
    
    @State private var selection: Loan?
    @State var newSelection: Selection?

    @State private var year = 1.0  
    @State var minYear = -50.0
    @State var maxYear = 50.0
    
    @State private var refRate = InterestRate(date: "", value: 0.0)
    
    
    var body: some View {
        NavigationSplitView(columnVisibility:$columnVisibility) {
            
            List(selection: $newSelection) {
                Section(content: {
                    CostRow(cost: loanData.getCost(), year: $year, netSalaryMonthly: economy.values.netSalaryMonthly)
                        .tag(Selection.cost(id: loanData.getCost().id))

                    if let suggestion = surplusSuggestion(
                        balance: economy.values.budgetBalance,
                        loanPaymentMonthly: economy.values.loanPaymentMonthly
                    ) {
                        SurplusBanner(suggestion: suggestion, targetTab: .budget, targetTitle: "Budget")
                    }
                }, header: {
                    Text(EconomyLocale.isSwedish ? "Kostnad" : "Cost").font(.callout)
                        .foregroundColor(.secondary)
                        .fontWeight(.bold)
                })
                
                ForEach(loanData.loans) { loan in
                    Section(content: {
                        LoanRow(loan: loan, year: $year)
                            //.tag(category)
                                .tag(Selection.loan(id: loan.id))
                                .swipeActions {
                                    Button(role: .destructive) {
                                        selection = nil
                                        loanData.remove(loan)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                
                        }
                    }, header: {
                        Text(loan.title)
                            .font(.callout)
                            .foregroundColor(.secondary)
                            .fontWeight(.bold)
                    })
                    //.disabled(categoryData.sortedEvents(typ: typ).isEmpty)
                }
            }
            .refreshable {
                print("Do your refresh work here")
                do {
                    // get latest reference rate
                    let url = URL(string: "https://api.riksbank.se/swea/v1/Observations/Latest/SECBREFEFF")!
                    let (data, _) = try await URLSession.shared.data(from: url)
                    let interestRate = try? JSONDecoder().decode(InterestRate.self, from: data)
                    if let rate = interestRate {
                        refRate = rate
                        ApiStatus.record(ApiStatus.riksbank, ok: true)
                        print(refRate.value)
                    }
                } catch {
                    // Something went wrong; clear the news
                    ApiStatus.record(ApiStatus.riksbank, ok: false)
                    print(error)
                }
            }
            //.navigationTitle("Skuldfri")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem (placement: .topBarTrailing) {
                    Button {
                        newLoan = Loan(size: nil, interest: 3, years: 1)
                        isAddingNewLoan = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        SettingsRequester.shared.request()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
                ToolbarItemGroup(placement: .topBarLeading) {
                    Menu {
                        // Styrränta display removed on user request; the fetch
                        // stays because it feeds the API status in Settings.
                        Picker(selection: /*@START_MENU_TOKEN@*/.constant(1)/*@END_MENU_TOKEN@*/, label: Text("Värdet på linjal:")) {
                            Text("År").tag(1)
                            Text("Ränta").tag(2)
                        }                            .pickerStyle(MenuPickerStyle()) // apply this if you want the picker to show as a sub-menu
                    } label: {
                        Label("Add", systemImage: "ellipsis")
                    }
                }
            }
            .sheet(isPresented: $isAddingNewLoan) {
                NavigationStack {
                    LoanEditor(loan: $newLoan)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button(EconomyLocale.isSwedish ? "Avbryt" : "Cancel") {
                                    isAddingNewLoan = false
                                }
                            }
                            ToolbarItem {
                                Button {
                                    loanData.add(newLoan)
                                    isAddingNewLoan = false
                                } label: {
                                    Text(EconomyLocale.isSwedish ? "Lägg till" : "Add")
                                }
                                .disabled(newLoan.title.isEmpty)
                            }
                        }
                }
            }
            if EconomyLocale.isSwedish {
                //Text("år \(year, specifier: "%.0f")").bold()
                Text("år \(String(Int(round(year)) + loanReferenceYear))").bold()
            }
            else {
                Text("year \(String(Int(round(year)) + loanReferenceYear))").bold()
            }
            SlidingRuler(value: $year,
                         in: minYear...maxYear,
                         step: 10,
                         snap: .fraction,
                         tick: .fraction,
                         formatter: NumberFormatter())
            .mask(
                LinearGradient(gradient: Gradient(colors: [Color.black.opacity(0), Color.black, Color.black,Color.black, Color.black, Color.black, Color.black.opacity(0)]), startPoint: .leading, endPoint: .trailing
          ))
            .padding(10)
            .onAppear {
                // Align the schedule with SalaryFeature's income year (shared key "year",
                // stored there as a calendar year). The ruler is an offset from loanReferenceYear.
                if let saved = UserDefaults.standard.object(forKey: "year") as? Int, saved > 1900 {
                    let offset = max(Int(minYear), min(Int(maxYear), saved - loanReferenceYear))
                    year = Double(offset)
                } else {
                    year = 0.0
                }
            }
            // Detta bestämmer vad som händer vid en selection av en cell
        } detail: {
            ZStack {
                switch(newSelection) {
                case .cost:
                    CostView(cost: loanData.getCost())
                case .loan(let id):
                    //if let loan = loanData.loans.first(where: { $0.id == id }) {
                    if let loanBinding = loanData.getBindingFromID(id) {
                        LoanEditor(loan: loanBinding)
                            .id(id) // fix for interest not updating correctly
                    }
                    //}
                default:
                    Text(EconomyLocale.isSwedish ? "Välj ett lån" : "Select a loan")
                }
            }
        }.navigationSplitViewStyle(.balanced)
    }
}

struct LoanList_Previews: PreviewProvider {
    static var previews: some View {
        LoanList(loanData: LoanData(), economy: EconomyStoreModel())
    }
}

#endif
