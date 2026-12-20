#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import TipKit

struct AnnuitetTip: Tip {
    /// Parameters-Rules
    @Parameter
    static var alreadyDiscovered: Bool = false
    
    var title: Text {
        Text(EconomyLocale.isSwedish ? "Annuitetslån?" : "Fixed-rate?")
    }
    
    var message: Text? {
        Text(EconomyLocale.isSwedish ? "Ett annuitetslån ger dig samma kostnad varje månad till en högre total kostnad." : "A fixed-rate mortgage gives you the convenience of having the same monthly cost at the price of a larger total cost.")
    }
    
    var rules: [Rule] {
        [
            #Rule(Self.$alreadyDiscovered) { $0 == false }
        ]
    }
}

struct RestTip: Tip {
    /// Parameters-Rules
    @Parameter
    static var alreadyDiscovered: Bool = false
    
    var title: Text {
        Text(EconomyLocale.isSwedish ? "Restskuld?" : "Balloon payment?")
    }
    
    var message: Text? {
        Text(EconomyLocale.isSwedish ? "Restskuld är vanligt vid ett billån för att erbjuda dig en lägre månadskostnad. Ofta är det ett krav på 20% handpenning." : "Balloon payments are common on car loans to offer a lower monthly cost. A 20% down payment is often required.")
    }
    
    var rules: [Rule] {
        [
            #Rule(Self.$alreadyDiscovered) { $0 == false }
        ]
    }
}

struct StepperTip: Tip {
    /// Parameters-Rules
    @Parameter
    static var alreadyDiscovered: Bool = false
    
    var title: Text {
        Text(EconomyLocale.isSwedish ? "Tips" : "Hint")
    }
    
    var message: Text? {
        Text(EconomyLocale.isSwedish ? "Håll inne +-knapparna för att ändra snabbare." : "Hold +-buttons for faster input.")
    }
    
    var rules: [Rule] {
        [
            #Rule(Self.$alreadyDiscovered) { $0 == false }
        ]
    }
}

struct YearTip: Tip {
    /// Parameters-Rules
    @Parameter
    static var alreadyDiscovered: Bool = false
    
    var title: Text {
        Text(EconomyLocale.isSwedish ? "Bolån" : "Home loan")
    }
    
    var message: Text? {
        Text(EconomyLocale.isSwedish ? "På ett bolån är avbetalningstiden oftast 50 år." : "On a home loan, the repayment period is usually 50 years.")
    }
    
    var rules: [Rule] {
        [
            #Rule(Self.$alreadyDiscovered) { $0 == false }
        ]
    }
}

struct DeductTip: Tip {
    /// Parameters-Rules
    @Parameter
    static var alreadyDiscovered: Bool = false
    
    var title: Text {
        Text(EconomyLocale.isSwedish ? "Skatteåterbäring" : "Tax refund")
    }
    
    var message: Text? {
        Text(EconomyLocale.isSwedish ? "Detta belopp förutsätter att du har betalt räntan hela kalenderåret samt att du inte har någon kvarskatt." : "This amount assumes you paid interest for the whole calendar year and have no remaining tax to pay.")
    }
    
    var rules: [Rule] {
        [
            #Rule(Self.$alreadyDiscovered) { $0 == false }
        ]
    }
}

struct TaxTip: Tip {
    /// Parameters-Rules
    @Parameter
    static var alreadyDiscovered: Bool = false
    
    var title: Text {
        Text(EconomyLocale.isSwedish ? "Avdrag" : "Deduction")
    }
    
    var message: Text? {
        Text(EconomyLocale.isSwedish ? "Du får skatteavdrag på 30% av betald ränta under året. Om du vill minska din månadskostnad måste du ansöka om jämkning." : "You get a tax deduction of 30% of interest paid during the year. To reduce your monthly cost you must apply for a tax assessment adjustment (jämkning).")
    }
    
    var rules: [Rule] {
        [
            #Rule(Self.$alreadyDiscovered) { $0 == false }
        ]
    }
}

struct AmorteringsTip: Tip {
    /// Parameters-Rules
    @Parameter
    static var alreadyDiscovered: Bool = false
    
    var title: Text {
        Text(EconomyLocale.isSwedish ? "Amorteringsgrad" : "Amortization rate")
    }
    
    var message: Text? {
        Text(EconomyLocale.isSwedish ? "Amorteringsgrad är den procentuella årliga amorteringen av ursprungssumman. Amorterar du mindre än 2 % innebär det i praktiken att du inte kommer betala tillbaka ditt lån inom 50 år, och därmed har en restskuld. För att åstadkomma det i appen, sätt en restskuld på 50 % tex. Amorterar du inte alls, sätt en rest på 100 %" : "Amortization rate is the annual amortization as a percentage of the original principal. If you amortize less than 2%, you will in practice not repay the loan within 50 years, and thus end up with a balloon payment. To model that in the app, set a balloon payment of 50%, for example. If you do not amortize at all, set a balloon of 100%.")
    }
    
    var rules: [Rule] {
        [
            #Rule(Self.$alreadyDiscovered) { $0 == false }
        ]
    }
}

#endif
