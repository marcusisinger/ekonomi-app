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

struct LoanList: View {
    @State private var columnVisibility =
    NavigationSplitViewVisibility.all
    //@ObservedObject var categoryData: CategoryData
    @ObservedObject var loanData: LoanData
    /// Shared economy store (net salary for the % line, surplus banner).
    @ObservedObject var economy: EconomyStoreModel
    @State private var selection: Loan?
    @State var newSelection: Selection?
    @State private var isAddingNewLoan = false
    @State private var showPaywall = false
    @ObservedObject private var store = StoreManager.shared
    @State private var newLoan = Loan()
    @ObservedObject private var householdStore = HouseholdStore.shared

    @State private var year = 1.0  
    @State var minYear = -50.0
    @State var maxYear = 50.0
    

    var body: some View {
        NavigationSplitView(columnVisibility:$columnVisibility) {
            VStack(spacing: 0) {
            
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
                
                if loanData.loans.isEmpty {
                    Section {
                        Text(EconomyLocale.isSwedish
                             ? "Inga lån ännu. Tryck på + för att lägga till ditt första lån."
                             : "No loans yet. Tap + to add your first loan.")
                            .foregroundStyle(.secondary)
                    }
                }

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
                                        Label(EconomyLocale.isSwedish ? "Ta bort" : "Delete", systemImage: "trash")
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
            // No pull-to-refresh: nothing visible updates on pull, and the
            // title / + / Settings gear live in SkuldfriView's top header
            // (a safeAreaInset), so no nav bar is kept here either.
            if EconomyLocale.isSwedish {
                //Text("år \(year, specifier: "%.0f")").bold()
                Text("år \(String(Int(round(year)) + loanReferenceYear))").bold()
            }
            else {
                Text("year \(String(Int(round(year)) + loanReferenceYear))").bold()
            }
            // Same feel as the salary ruler: one year per mark and no
            // snap, so a fling glides through years with inertia instead
            // of jumping a whole decade at a time.
            SlidingRuler(value: $year,
                         in: minYear...maxYear,
                         step: 1,
                         snap: .none,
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
            }
            // Header inset on the sidebar VStack: an inset on the
            // NavigationSplitView reserves no space, so the first section
            // header ("Kostnad") sat behind the header. No nav bar is kept
            // here either — it would sit under the header.
            .safeAreaInset(edge: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(householdTitle)
                        .font(.title2.weight(.bold))
                        .lineLimit(1)
                    HStack(spacing: 8) {
                        Text(EconomyLocale.isSwedish ? "Lån" : "Loans")
                            .font(.title2.weight(.bold))
                            .lineLimit(1)
                        Spacer()
                        Button {
                            // Free tier: one loan. Additional loans are Pro.
                            if loanData.loans.count >= 1 && !store.isPro {
                                showPaywall = true
                            } else {
                                newLoan = Loan(size: nil, interest: 3, years: 1)
                                isAddingNewLoan = true
                            }
                        } label: {
                            Image(systemName: "plus")
                                .font(.title3)
                                .padding(6)
                                .background(Color(.secondarySystemBackground), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(EconomyLocale.isSwedish ? "Lägg till lån" : "Add loan")
                        .accessibilityIdentifier("add-loan-button")
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
            }
            .sheet(isPresented: $showPaywall) { PaywallView() }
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

    private var householdTitle: String {
        let name = householdStore.household.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty
            ? (EconomyLocale.isSwedish ? "Hushåll" : "Household") : name
    }
}

struct LoanList_Previews: PreviewProvider {
    static var previews: some View {
        LoanList(loanData: LoanData(), economy: EconomyStoreModel())
    }
}

#endif
