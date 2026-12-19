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
        Text("Restskuld?")
    }
    
    var message: Text? {
        Text("Restskuld är vanligt vid ett billån för att erbjuda dig en lägre månadskostnad. Ofta är det ett krav på 20% handpenning.")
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
        Text("Bolån")
    }
    
    var message: Text? {
        Text("På ett bolån är avbetalningstiden oftast 50 år.")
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
        Text("Skatteåterbäring")
    }
    
    var message: Text? {
        Text("Detta belopp förutsätter att du har betalt räntan hela kalenderåret samt att du inte har någon kvarskatt.")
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
        Text("Avdrag")
    }
    
    var message: Text? {
        Text("Du får skatteavdrag på 30% av betald ränta under året. Om du vill minska din månadskostnad måste du ansöka om jämkning.")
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
        Text("Amorteringsgrad")
    }
    
    var message: Text? {
        Text("Amorteringsgrad är den procentuella årliga amorteringen av ursprungssumman. Amorterar du mindre än 2 % innebär det i praktiken att du inte kommer betala tillbaka ditt lån inom 50 år, och därmed har en restskuld. För att åstadkomma det i appen, sätt en restskuld på 50 % tex. Amorterar du inte alls, sätt en rest på 100 %")
    }
    
    var rules: [Rule] {
        [
            #Rule(Self.$alreadyDiscovered) { $0 == false }
        ]
    }
}

#endif
