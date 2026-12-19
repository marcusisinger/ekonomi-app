#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import TipKit

struct KyrkaTip: Tip {
    /// Parameters-Rules
    @Parameter
    static var alreadyDiscovered: Bool = false
    
    var title: Text {
        Text("Kyrkoavgift")
    }
    
    var message: Text? {
        Text("Använd denna knappen om personen är medlem i svenska kyrkan.")
    }
    
    var rules: [Rule] {
        [
            #Rule(Self.$alreadyDiscovered) { $0 == false }
        ]
    }
}

struct FackTip: Tip {
    /// Parameters-Rules
    @Parameter
    static var alreadyDiscovered: Bool = false
    
    var title: Text {
        Text("Facklig medlem")
    }
    
    var message: Text? {
        Text("Använd denna knappen om personen får 10% extra från sin arbetsgivare i form av föräldralön.")
    }
    
    var rules: [Rule] {
        [
            #Rule(Self.$alreadyDiscovered) { $0 == false }
        ]
    }
}


struct KolumnTip: Tip {
    /// Parameters-Rules
    @Parameter
    static var alreadyDiscovered: Bool = false
    
    var title: Text {
        Text("SkattekolumnRow")
    }
    
    var message: Text? {
        Text("Om du inte har koll på vad din kolumn ska vara är den förmodligen 1, den gäller om du är under 66 år och jobbar i Sverige.")
    }
    
    var rules: [Rule] {
        [
            #Rule(Self.$alreadyDiscovered) { $0 == false }
        ]
    }
}

#endif
