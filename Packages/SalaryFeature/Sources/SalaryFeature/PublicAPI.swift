import Foundation
import EconomyKit
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Errors are kept separate from sentinel values such as 0 or -1, so a failed
/// public API request cannot be mistaken for a valid salary, tax, or benefit.
public enum PublicAPIError: Error, Equatable {
    case invalidURL
    case httpStatus(Int)
    case emptyResponse
    case invalidJSON(String)
    case invalidResponse(String)

    var httpStatusValue: Int {
        if case .httpStatus(let status) = self { return status }
        return -1
    }
}

public enum PublicAPIClient {
    public static func decode<T: Decodable>(
        _ data: Data,
        as type: T.Type,
        context: String
    ) throws -> T {
        guard !data.isEmpty else { throw PublicAPIError.emptyResponse }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw PublicAPIError.invalidJSON(context)
        }
    }

    public static func fetch<T: Decodable>(
        _ request: URLRequest,
        as type: T.Type,
        context: String
    ) async throws -> T {
        try requireReferenceDataSharing()
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw PublicAPIError.invalidResponse("\(context): missing HTTP response")
        }
        guard http.statusCode == 200 else {
            throw PublicAPIError.httpStatus(http.statusCode)
        }
        return try decode(data, as: type, context: context)
    }

    static func requireReferenceDataSharing() throws {
        guard ReferenceDataSharing.allowsReferenceDataRequests else {
            throw PublicAPIError.invalidResponse("Reference-data sharing has not been allowed")
        }
    }
}
