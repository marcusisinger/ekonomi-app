#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
// This file was generated from JSON Schema using quicktype, do not modify it directly.
// To parse the JSON, add this file to your project and do:
//
//   let pbb = try? JSONDecoder().decode(Pbb.self, from: jsonData)

import Foundation

// MARK: - Pbb
struct Pbb: Codable {
    let columns: [Column]
    let comments: [String]
    let data: [Datum]
    let metadata: [JSONAny]
}

// MARK: - Column
struct Column: Codable {
    let code, text, type: String
}

// MARK: - Datum
struct Datum: Codable {
    let key, values: [String]
}

// MARK: - Body
struct Body: Codable {
    let query: [Query]
    let response: Response
}

// MARK: - Query
struct Query: Codable {
    let code: String
    let selection: Selection
}

// MARK: - Selection
struct Selection: Codable {
    let filter: String
    let values: [String]
}

// MARK: - Response
struct Response: Codable {
    let format: String
}


class Fkassa: ObservableObject {
    private static let pbbCachePrefix = "fkassa.pbb."

    private static func pbbCacheKey(år: Int) -> String {
        "\(pbbCachePrefix)\(år)"
    }

    private static func cachedPBB(år: Int) -> Int? {
        let value = UserDefaults.standard.integer(forKey: pbbCacheKey(år: år))
        return value > 0 ? value : nil
    }
    
    func getPBB(år: Int) async throws -> Int {
        guard år > 0 else {
            ApiStatus.record(ApiStatus.scb, ok: false)
            throw PublicAPIError.invalidResponse("Invalid price-base request")
        }
        let cached = Self.cachedPBB(år: år)
        if !ReferenceDataSharing.allowsReferenceDataRequests, let cached {
            return cached
        }
        guard var components = URLComponents(string: "https://api.scb.se") else {
            ApiStatus.record(ApiStatus.scb, ok: false)
            throw PublicAPIError.invalidResponse("Invalid price-base request")
        }
        components.path = "/OV0104/v1/doris/sv/ssd/START/PR/PR0101/PR0101E/Basbeloppet"
        guard let url = components.url else {
            ApiStatus.record(ApiStatus.scb, ok: false)
            throw PublicAPIError.invalidURL
        }
        
        let body = Body(query: [Query(code: "Tid", selection: Selection(filter: "item", values: [String(år)]))], response: Response(format: "json"))
     
        let jsonData = try JSONEncoder().encode(body)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        // insert json data to the request
        request.httpBody = jsonData
        
        do {
            let scb = try await PublicAPIClient.fetch(
                request, as: Pbb.self, context: "price base amount"
            )
            guard let datum = scb.data.first,
                  let raw = datum.values.first,
                  let prisbasbelopp = Int(raw), prisbasbelopp > 0 else {
                throw PublicAPIError.invalidResponse("Missing price base amount")
            }
            UserDefaults.standard.set(prisbasbelopp, forKey: Self.pbbCacheKey(år: år))
            ApiStatus.record(ApiStatus.scb, ok: true)
            return prisbasbelopp
        } catch {
            ApiStatus.record(ApiStatus.scb, ok: false)
            if let cached {
                return cached
            }
            throw error
        }
    }
    
    /// Fetches the prisbasbelopp and returns the net dagpenning (8h).
    func getUtbetalning(lön: Int, år: Int, skattesats: Double) async throws -> Int {
        guard lön >= 0, år > 0, skattesats.isFinite,
              (0...100).contains(skattesats) else {
            throw PublicAPIError.invalidResponse("Invalid daily-benefit input")
        }
        let pbb = try await getPBB(år: år)
        guard pbb <= Int.max / 10 else {
            throw PublicAPIError.invalidResponse("Price base amount is too large")
        }
        let result = FkassaAPI.dagpenning(lön: lön, maxSgi: 10 * pbb, skattesats: skattesats)
        guard result >= 0 else {
            throw PublicAPIError.invalidResponse("Invalid daily-benefit result")
        }
        return result
    }
}

// MARK: - Encode/decode helpers

class JSONNull: Codable {
    
    public static func == (lhs: JSONNull, rhs: JSONNull) -> Bool {
        return true
    }
    
    public init() {}
    
    public required init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if !container.decodeNil() {
            throw DecodingError.typeMismatch(JSONNull.self, DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Wrong type for JSONNull"))
        }
    }
    
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encodeNil()
    }
}

class JSONCodingKey: CodingKey {
    let key: String
    
    required init?(intValue: Int) {
        return nil
    }
    
    required init?(stringValue: String) {
        key = stringValue
    }
    
    var intValue: Int? {
        return nil
    }
    
    var stringValue: String {
        return key
    }
}

class JSONAny: Codable {
    
    let value: Any
    
    static func decodingError(forCodingPath codingPath: [CodingKey]) -> DecodingError {
        let context = DecodingError.Context(codingPath: codingPath, debugDescription: "Cannot decode JSONAny")
        return DecodingError.typeMismatch(JSONAny.self, context)
    }
    
    static func encodingError(forValue value: Any, codingPath: [CodingKey]) -> EncodingError {
        let context = EncodingError.Context(codingPath: codingPath, debugDescription: "Cannot encode JSONAny")
        return EncodingError.invalidValue(value, context)
    }
    
    static func decode(from container: SingleValueDecodingContainer) throws -> Any {
        if let value = try? container.decode(Bool.self) {
            return value
        }
        if let value = try? container.decode(Int64.self) {
            return value
        }
        if let value = try? container.decode(Double.self) {
            return value
        }
        if let value = try? container.decode(String.self) {
            return value
        }
        if container.decodeNil() {
            return JSONNull()
        }
        throw decodingError(forCodingPath: container.codingPath)
    }
    
    static func decode(from container: inout UnkeyedDecodingContainer) throws -> Any {
        if let value = try? container.decode(Bool.self) {
            return value
        }
        if let value = try? container.decode(Int64.self) {
            return value
        }
        if let value = try? container.decode(Double.self) {
            return value
        }
        if let value = try? container.decode(String.self) {
            return value
        }
        if let value = try? container.decodeNil() {
            if value {
                return JSONNull()
            }
        }
        if var container = try? container.nestedUnkeyedContainer() {
            return try decodeArray(from: &container)
        }
        if var container = try? container.nestedContainer(keyedBy: JSONCodingKey.self) {
            return try decodeDictionary(from: &container)
        }
        throw decodingError(forCodingPath: container.codingPath)
    }
    
    static func decode(from container: inout KeyedDecodingContainer<JSONCodingKey>, forKey key: JSONCodingKey) throws -> Any {
        if let value = try? container.decode(Bool.self, forKey: key) {
            return value
        }
        if let value = try? container.decode(Int64.self, forKey: key) {
            return value
        }
        if let value = try? container.decode(Double.self, forKey: key) {
            return value
        }
        if let value = try? container.decode(String.self, forKey: key) {
            return value
        }
        if let value = try? container.decodeNil(forKey: key) {
            if value {
                return JSONNull()
            }
        }
        if var container = try? container.nestedUnkeyedContainer(forKey: key) {
            return try decodeArray(from: &container)
        }
        if var container = try? container.nestedContainer(keyedBy: JSONCodingKey.self, forKey: key) {
            return try decodeDictionary(from: &container)
        }
        throw decodingError(forCodingPath: container.codingPath)
    }
    
    static func decodeArray(from container: inout UnkeyedDecodingContainer) throws -> [Any] {
        var arr: [Any] = []
        while !container.isAtEnd {
            let value = try decode(from: &container)
            arr.append(value)
        }
        return arr
    }
    
    static func decodeDictionary(from container: inout KeyedDecodingContainer<JSONCodingKey>) throws -> [String: Any] {
        var dict = [String: Any]()
        for key in container.allKeys {
            let value = try decode(from: &container, forKey: key)
            dict[key.stringValue] = value
        }
        return dict
    }
    
    static func encode(to container: inout UnkeyedEncodingContainer, array: [Any]) throws {
        for value in array {
            if let value = value as? Bool {
                try container.encode(value)
            } else if let value = value as? Int64 {
                try container.encode(value)
            } else if let value = value as? Double {
                try container.encode(value)
            } else if let value = value as? String {
                try container.encode(value)
            } else if value is JSONNull {
                try container.encodeNil()
            } else if let value = value as? [Any] {
                var container = container.nestedUnkeyedContainer()
                try encode(to: &container, array: value)
            } else if let value = value as? [String: Any] {
                var container = container.nestedContainer(keyedBy: JSONCodingKey.self)
                try encode(to: &container, dictionary: value)
            } else {
                throw encodingError(forValue: value, codingPath: container.codingPath)
            }
        }
    }
    
    static func encode(to container: inout KeyedEncodingContainer<JSONCodingKey>, dictionary: [String: Any]) throws {
        for (key, value) in dictionary {
            let key = JSONCodingKey(stringValue: key)!
            if let value = value as? Bool {
                try container.encode(value, forKey: key)
            } else if let value = value as? Int64 {
                try container.encode(value, forKey: key)
            } else if let value = value as? Double {
                try container.encode(value, forKey: key)
            } else if let value = value as? String {
                try container.encode(value, forKey: key)
            } else if value is JSONNull {
                try container.encodeNil(forKey: key)
            } else if let value = value as? [Any] {
                var container = container.nestedUnkeyedContainer(forKey: key)
                try encode(to: &container, array: value)
            } else if let value = value as? [String: Any] {
                var container = container.nestedContainer(keyedBy: JSONCodingKey.self, forKey: key)
                try encode(to: &container, dictionary: value)
            } else {
                throw encodingError(forValue: value, codingPath: container.codingPath)
            }
        }
    }
    
    static func encode(to container: inout SingleValueEncodingContainer, value: Any) throws {
        if let value = value as? Bool {
            try container.encode(value)
        } else if let value = value as? Int64 {
            try container.encode(value)
        } else if let value = value as? Double {
            try container.encode(value)
        } else if let value = value as? String {
            try container.encode(value)
        } else if value is JSONNull {
            try container.encodeNil()
        } else {
            throw encodingError(forValue: value, codingPath: container.codingPath)
        }
    }
    
    public required init(from decoder: Decoder) throws {
        if var arrayContainer = try? decoder.unkeyedContainer() {
            self.value = try JSONAny.decodeArray(from: &arrayContainer)
        } else if var container = try? decoder.container(keyedBy: JSONCodingKey.self) {
            self.value = try JSONAny.decodeDictionary(from: &container)
        } else {
            let container = try decoder.singleValueContainer()
            self.value = try JSONAny.decode(from: container)
        }
    }
    
    public func encode(to encoder: Encoder) throws {
        if let arr = self.value as? [Any] {
            var container = encoder.unkeyedContainer()
            try JSONAny.encode(to: &container, array: arr)
        } else if let dict = self.value as? [String: Any] {
            var container = encoder.container(keyedBy: JSONCodingKey.self)
            try JSONAny.encode(to: &container, dictionary: dict)
        } else {
            var container = encoder.singleValueContainer()
            try JSONAny.encode(to: &container, value: self.value)
        }
    }
}

#endif
