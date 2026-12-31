import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking   // URLSession/HTTPURLResponse live here on Linux
#endif

// Network layer for Skatteverket tax tables. Pure lookup math lives in SalaryTax.swift.

public enum SkattError: Error {
    case badURL
    case badResponse(Int)
}

public struct SkattService {
    /// Fetch one page of a tax table (tabellnr + year) from Skatteverkets rowstore.
    public static func kolumner(tabell: Int, år: Int) async throws -> Skattekolumn {
        guard let url = SalaryTax.url(tabell: tabell, år: år) else { throw SkattError.badURL }
        do {
            return try await PublicAPIClient.fetch(
                URLRequest(url: url), as: Skattekolumn.self, context: "tax table"
            )
        } catch let error as PublicAPIError {
            throw SkattError.badResponse(error.httpStatusValue)
        }
    }
}