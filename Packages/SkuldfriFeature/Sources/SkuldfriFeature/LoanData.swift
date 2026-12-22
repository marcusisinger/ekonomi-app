#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

class LoanData: ObservableObject {        
    @Published var loans: [Loan] = [Loan(symbol: "house.fill", 
             color: Color.blue.rgbaColor, 
             title: EconomyLocale.isSwedish ? "Bolån" : "Home equity", 
             size: EconomyLocale.isSwedish ? 1_000_000 : 100_000,
             interest: 2.5,
             years: 50,
             includeDownPayment: true,
             downPayment: 15,
             startYear: 2021
                ),
        Loan(symbol: "car.fill", 
                 color: Color.yellow.rgbaColor, 
             title: EconomyLocale.isSwedish ? "Billån" : "Car loan", 
             annuitet: true,
             size: EconomyLocale.isSwedish ? 200_000 : 20_000,
             interest: 8.0,
             years: 3,
             includeRest: true,
             restPercent: 50
            )
    ] // dict init
    
    
    func add(_ loan: Loan) {
        loans.append(loan)
    }
    
    func remove(_ loan: Loan) {
        loans.removeAll { $0.id == loan.id}
    }
    
    func getBills() -> [Bill] {
        var allBills : [Bill] = []
        for loan in loans {
            allBills += loan.paybackSchedule
        }
        return allBills
    }
    
    func getCost() -> Cost {
        return Cost(bills: self.getBills())
    }
    
    func getSumOfLoans() -> Int {
        return loans
            .reduce(0) { $0 + $1.amount}
    }
    
    func getBindingToLoan(_ loan: Loan) -> Binding<Loan>? {
        Binding<Loan>(
            get: {
                guard let index = self.loans.firstIndex(where: { $0.id == loan.id }) else { return Loan.delete }
                return self.loans[index]
            },
            set: { loan in
                guard let index = self.loans.firstIndex(where: { $0.id == loan.id }) else { return }
                self.loans[index] = loan            }
        )
    }
    
    func getMinStartYear() -> Int {
        return loans.sorted { $0.start < $1.start }.first!.start
    }
    
    func getMaxStartYear() -> Int {
        return loans.sorted { $0.start > $1.start }.first!.start
    }
    
    func getBindingFromID(_ id: UUID) -> Binding<Loan>? {
        Binding<Loan>(
            get: {
                guard let index = self.loans.firstIndex(where: { $0.id == id }) else { return Loan.delete }
                return self.loans[index]
            },
            set: { loan in
                guard let index = self.loans.firstIndex(where: { $0.id == id }) else { return }
                self.loans[index] = loan            }
        )
    }

    /// The household this store currently holds, set by `load(householdID:)`. `save()` writes back to the same household's file.
    private var householdID: UUID?

    private static func fileURL(householdID: UUID?) -> URL {
        HouseholdDataFiles.url(in: HouseholdDataFiles.documentDirectory, kind: .loans, householdID: householdID)
    }

    /// Loads the loans for one household. On first load after the
    /// household-partitioning upgrade the legacy global `loans.data` is
    /// claimed by this household (see HouseholdDataFiles).
    func load(householdID: UUID? = nil) {
        self.householdID = householdID
        if let householdID {
            HouseholdDataFiles.migrateLegacyIfNeeded(kind: .loans, householdID: householdID, in: HouseholdDataFiles.documentDirectory)
        }
        do {
            let data = try Data(contentsOf: LoanData.fileURL(householdID: householdID))
            let loans = try JSONDecoder().decode([Loan].self, from: data)
            print("Loans loaded: \(loans.count)")
            self.loans = loans
        } catch {
            print("Failed to load from file.")
        }
    }

    func save() {
        do {
            let data = try JSONEncoder().encode(loans) // TODO change
            try data.write(to: LoanData.fileURL(householdID: householdID), options: [.atomic, .completeFileProtection])
            print("Loans saved")
        } catch {
            print("Unable to save loans")
        }
    }
    
}

#endif
