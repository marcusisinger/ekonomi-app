#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

struct ResultRow: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let brutto: Int
    let netto: Int
}

struct Föräldrapenning : Identifiable {
    var id = UUID()
    var netto1: Int = 0
    var netto2: Int = 0
    var skatt1: Int = 0
    var skatt2: Int = 0
    var proc1: Double = 0.0
    var proc2: Double = 0.0
    var utbetalning1: Int = 0
    var utbetalning2: Int = 0
    var månader1: Double = 0.0
    var månader2: Double = 0.0
    var dagarPerVecka1: Int = 7
    var dagarPerVecka2: Int = 7
    var omfattning1: Int = 100
    var omfattning2: Int = 100
    var dagslön1: Int = 0
    var dagslön2: Int = 0
}

struct SkatteInfo : Identifiable {
    var id = UUID()
    var kommun: String = ""
    var tabell: Int = 0
    var kolumn: Int = 1
    var skattesats: Double = 0.0
    var kommunalskatt: Double = 0.0
    var landstingsskatt: Double = 0.0
    var begravningsavgift: Double = 0.0
}

#endif
