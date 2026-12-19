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

    // Keep for backwards comp, load previous data
    private static func getFileURL() throws -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("loans.data")
    }
    
    func load() {
        do {
            let fileURL = try LoanData.getFileURL()
            let data = try Data(contentsOf: fileURL)
            let loans = try JSONDecoder().decode([Loan].self, from: data)
            print("Loans loaded: \(loans.count)")
            self.loans = loans
        } catch {
            print("Failed to load from file.")
        }
    }
    
    func save() {
        do {
            let fileURL = try LoanData.getFileURL()
            let data = try JSONEncoder().encode(loans) // TODO change
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
            print("Loans saved")
        } catch {
            print("Unable to save loans")
        }
    }
    
}

#endif
