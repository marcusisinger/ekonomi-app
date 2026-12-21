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
    
    func getPBB(år: Int) async throws -> Int {        
        var components = URLComponents(string: "https://api.scb.se")!
        components.path = "/OV0104/v1/doris/sv/ssd/START/PR/PR0101/PR0101E/Basbeloppet"
        guard let url = components.url else { fatalError("Missing URL") }
        
        let body = Body(query: [Query(code: "Tid", selection: Selection(filter: "item", values: [String(år)]))], response: Response(format: "json"))
     
        let jsonData = try JSONEncoder().encode(body)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        // insert json data to the request
        request.httpBody = jsonData
        
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            print("network error")
            ApiStatus.record(ApiStatus.scb, ok: false)
            return 0
        }
        
        do {
            let scb = try JSONDecoder().decode(Pbb.self, from: data) 
            let prisbasbelopp = Int(scb.data[0].values[0])!
            print("pbb: \(prisbasbelopp)")
            ApiStatus.record(ApiStatus.scb, ok: true)
            return prisbasbelopp
        } catch let jsonError as NSError {
            print("JSON decode failed: \(jsonError)")
            ApiStatus.record(ApiStatus.scb, ok: false)
            return -1
        }
    }
    
    /// Net daily benefit (dagpenning, 8h) for a gross monthly salary.
    ///
    /// Law: Socialförsäkringsbalken (2010:110) 2 kap. 22 § — sjukpenningnivå
    /// equals the 28 kap. 7 § 1 beräkningsunderlag: 80 % of SGI × 0.97, per day
    /// (SGI/365). §26 caps SGI at 10 prisbasbelopp. §22: if full benefit does
    /// not exceed 250 kr/day, grundnivån (250 kr/day, §23) applies instead.
    /// Tax is applied by the caller with the effective rate from the chosen
    /// municipality's tax table (not a flat rate).
    public static func dagpenningBrutto(lön: Int, maxSgi: Int) -> Double {
        let sgi = min(12 * lön, maxSgi)
        return max(0.97 * 0.8 / 365 * Double(sgi), 250)
    }

    /// Net dagpenning (8h) after tax. `skattesats` is the effective rate in
    /// percent (e.g. 32.5), derived from the municipality's tax table.
    public static func dagpenning(lön: Int, maxSgi: Int, skattesats: Double) -> Int {
        Int(round(dagpenningBrutto(lön: lön, maxSgi: maxSgi) * (1 - skattesats / 100)))
    }

    /// Fetches the prisbasbelopp and returns the net dagpenning (8h).
    func getUtbetalning(lön: Int, år: Int, skattesats: Double) async throws -> Int {
        let pbb = try await getPBB(år: år)
        return Self.dagpenning(lön: lön, maxSgi: 10 * pbb, skattesats: skattesats)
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
