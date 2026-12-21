import Foundation

/// Pure dagpenning math (no Combine/SwiftUI), so it is testable on Linux.
/// Law: Socialförsäkringsbalken (2010:110) 2 kap.
/// § 18: 80 % of SGI, reduced by factor 0.97, per day (SGI/365).
/// § 20: SGI capped at 10 × prisbasbelopp. § 19: if the full benefit does
/// not exceed 250 kr/day, grundnivån (250 kr/day) applies instead.
/// Tax is applied by the caller with the effective rate from the chosen
/// municipality's tax table (not a flat rate).
public enum FkassaAPI {

    /// Gross daily benefit (dagpenning, 8h) for a gross monthly salary.
    public static func dagpenningBrutto(lön: Int, maxSgi: Int) -> Double {
        let sgi = min(12 * lön, maxSgi)
        return max(0.97 * 0.8 / 365 * Double(sgi), 250)
    }

    /// Net dagpenning (8h) after tax. `skattesats` is the effective rate in
    /// percent (e.g. 32.5), derived from the municipality's tax table.
    public static func dagpenning(lön: Int, maxSgi: Int, skattesats: Double) -> Int {
        Int(round(dagpenningBrutto(lön: lön, maxSgi: maxSgi) * (1 - skattesats / 100)))
    }
}
