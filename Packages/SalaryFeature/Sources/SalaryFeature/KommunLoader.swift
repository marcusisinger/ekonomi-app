import Foundation

// Helpers extracted from the old (deleted) ContentView.swift. They are still
// used by CalcSettings.kommunlista() and SalaryInputView, so they live on in
// their own file. Pure Foundation — no SwiftUI needed.

struct Kommuner: Codable {
    let lista: [String]
}

/// Load the municipality list from the bundled kommuner.json resource.
func loadJson(filename fileName: String) -> [String]? {
    if let url = Bundle.module.url(forResource: fileName, withExtension: "json") {
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            let jsonData = try decoder.decode(Kommuner.self, from: data)
            return jsonData.lista
        } catch {
            print("error:\(error)")
        }
    }
    print("file not found: \(fileName)")
    return ["error"]
}

/// Shared decimal number formatter (space grouping, no decimals), used by the
/// salary input field.
let formatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.groupingSize = 3
    formatter.groupingSeparator = " "
    formatter.zeroSymbol = ""
    formatter.allowsFloats = false
    return formatter
}()
