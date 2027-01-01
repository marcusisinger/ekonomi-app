import Foundation
import EconomyKit

// Built-in categories offered when importing a bank statement and from
// the Budget "+" menu. Pure model code (no SwiftUI) so the matching
// rules are unit-testable; the views only render these definitions.
//
// The point: a bank's category column ("Övriga utgifter") or a payee
// ("ICA STHLM") should land in ONE shared category, not spawn a new
// category per suggestion with a random icon and colour.

public struct DefaultCategoryDef: Sendable, Identifiable, Equatable {
    public var key: String
    public var titleSwedish: String
    public var titleEnglish: String
    public var symbol: String
    public var color: RGBAColor
    public var type: CategoryType
    /// Bank "Kategori" values (folded, see `fold`) that map to this
    /// default, e.g. Nordea's "Övriga utgifter" -> `ovrigt`.
    public var bankCategoryAliases: [String]
    /// Folded payee substrings, e.g. "ica" or "tele2".
    public var payeeKeywords: [String]

    public var id: String { key }
    public var title: String { EconomyLocale.isSwedish ? titleSwedish : titleEnglish }

    public init(key: String, titleSwedish: String, titleEnglish: String,
                symbol: String, color: RGBAColor, type: CategoryType,
                bankCategoryAliases: [String] = [], payeeKeywords: [String] = []) {
        self.key = key
        self.titleSwedish = titleSwedish
        self.titleEnglish = titleEnglish
        self.symbol = symbol
        self.color = color
        self.type = type
        self.bankCategoryAliases = bankCategoryAliases.map(Self.fold)
        self.payeeKeywords = payeeKeywords.map(Self.fold)
    }

    public static func fold(_ s: String) -> String {
        s.uppercased()
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

public enum DefaultCategories {

    public static let all: [DefaultCategoryDef] = [
        DefaultCategoryDef(
            key: "boende", titleSwedish: "Boende", titleEnglish: "Home",
            symbol: "house.fill", color: RGBAColor(r: 0.25, g: 0.45, b: 0.95, a: 1), type: .expense,
            bankCategoryAliases: ["hyra", "boende", "bostad", "el", "energi", "värme", "vatten", "avlopp", "fastighetsskatt"],
            payeeKeywords: ["hyra", "hyresvärd", "bostad", "elbolag", "vatten", "värme", "avfall", "fastighets", "elverket", "fortum"]),
        DefaultCategoryDef(
            key: "livsmedel", titleSwedish: "Livsmedel", titleEnglish: "Food",
            symbol: "carrot.fill", color: RGBAColor(r: 0.30, g: 0.75, b: 0.35, a: 1), type: .expense,
            bankCategoryAliases: ["livsmedel", "mataffär", "mat", "dagligvaror", "livsmedelsbutik"],
            payeeKeywords: ["ica", "coop", "willys", "hemköp", "lidl", "alex", "mathem", "city gross", "kronan", "spar", "meny", "mcdonalds"]),
        DefaultCategoryDef(
            key: "transport", titleSwedish: "Transport", titleEnglish: "Transport",
            symbol: "car.fill", color: RGBAColor(r: 0.95, g: 0.60, b: 0.15, a: 1), type: .expense,
            bankCategoryAliases: ["transport", "bil", "resa", "flygresa", "tåg", "kollektivtrafik", "parkering", "bensin", "drivmedel", "fordon"],
            payeeKeywords: ["bensin", "diesel", "okq8", "circle k", "shell", "st1", "tåg", "sj ab", "flyg", "parkering", "sl", "västtrafik", "skånetrafiken"]),
        DefaultCategoryDef(
            key: "forsakringar", titleSwedish: "Försäkringar", titleEnglish: "Insurance",
            symbol: "umbrella.fill", color: RGBAColor(r: 0.60, g: 0.40, b: 0.85, a: 1), type: .expense,
            bankCategoryAliases: ["försäkring", "försäkringar", "personförsäkring", "personförsäkringar", "sjukförsäkring", "hemförsäkring", "bilförsäkring"],
            payeeKeywords: ["försäkring", "if", "folksam", "sak", "trygg-hansa", "akademikerför", "länsförsäkringar", "avanza", "nordea liv"]),
        DefaultCategoryDef(
            key: "noje", titleSwedish: "Nöje & fritid", titleEnglish: "Entertainment & leisure",
            symbol: "gamecontroller.fill", color: RGBAColor(r: 0.90, g: 0.30, b: 0.45, a: 1), type: .expense,
            bankCategoryAliases: ["nöje", "fritid", "nöje & fritid", "nöje och fritid", "underhållning", "kultur", "nöje/fritid"],
            payeeKeywords: ["spotify", "netflix", "steam", "hbo", "disney", "svt play", "cinemacity", "playstation", "xbox"]),
        DefaultCategoryDef(
            key: "halsa", titleSwedish: "Hälsa", titleEnglish: "Health",
            symbol: "cross.case.fill", color: RGBAColor(r: 0.15, g: 0.70, b: 0.65, a: 1), type: .expense,
            bankCategoryAliases: ["hälsa", "vård", "medicin", "apotek", "tandvård", "sjukvård"],
            payeeKeywords: ["apotek", "vårdcentral", "tandvård", "vård", "sjukhus", "1177", "kry", "medicare", "friskvård"]),
        DefaultCategoryDef(
            key: "hushall", titleSwedish: "Hushåll & hem", titleEnglish: "Household",
            symbol: "refrigerator.fill", color: RGBAColor(r: 0.45, g: 0.55, b: 0.65, a: 1), type: .expense,
            bankCategoryAliases: ["hushåll", "hem", "hem & hushåll", "hem och hushåll", "inredning", "byggvaror"],
            payeeKeywords: ["elgiganten", "ikea", "byggmax", "biltema", "rusta", "jysk", "clas ohlson", "expert", "mediamarkt"]),
        DefaultCategoryDef(
            key: "telefon", titleSwedish: "Telefon & internet", titleEnglish: "Phone & internet",
            symbol: "network", color: RGBAColor(r: 0.15, g: 0.65, b: 0.85, a: 1), type: .expense,
            bankCategoryAliases: ["telefon", "telekom", "internet", "bredband", "mobil", "telefoni"],
            payeeKeywords: ["tele2", "hallon", "telenor", "comviq", "three", "telia", "bredband2", "bahnhof", "tre", "mobil"]),
        DefaultCategoryDef(
            key: "klader", titleSwedish: "Kläder & skor", titleEnglish: "Clothing & shoes",
            symbol: "tshirt.fill", color: RGBAColor(r: 0.90, g: 0.75, b: 0.20, a: 1), type: .expense,
            bankCategoryAliases: ["kläder", "skor", "mode", "klädesplagg"],
            payeeKeywords: ["h&m", "zara", "vero moda", "adidas", "nike", "skopunkten", "gina tricot", "lindex"]),
        DefaultCategoryDef(
            key: "ovrigt", titleSwedish: "Övrigt", titleEnglish: "Other",
            symbol: "tag.fill", color: RGBAColor(r: 0.55, g: 0.55, b: 0.58, a: 1), type: .expense,
            bankCategoryAliases: ["övrigt", "övriga utgifter", "ovrigt", "other", "diverse", "övrigt/misc"]),
        DefaultCategoryDef(
            key: "lon", titleSwedish: "Lön", titleEnglish: "Salary",
            symbol: "banknote.fill", color: RGBAColor(r: 0.25, g: 0.70, b: 0.35, a: 1), type: .income,
            bankCategoryAliases: ["lön", "salary", "inkomst", "lön inkomst"],
            payeeKeywords: ["lön", "salary"]),
        DefaultCategoryDef(
            key: "pension", titleSwedish: "Pension", titleEnglish: "Pension",
            symbol: "person.fill", color: RGBAColor(r: 0.45, g: 0.55, b: 0.65, a: 1), type: .income,
            bankCategoryAliases: ["pension"],
            payeeKeywords: ["pension"]),
        DefaultCategoryDef(
            key: "ovrig-inkomst", titleSwedish: "Övrig inkomst", titleEnglish: "Other income",
            symbol: "dollarsign", color: RGBAColor(r: 0.55, g: 0.55, b: 0.58, a: 1), type: .income,
            bankCategoryAliases: ["övrig inkomst", "other income", "övriga inkomster"]),
    ]

    public static func def(forKey key: String) -> DefaultCategoryDef? {
        all.first { $0.key == key }
    }

    /// Locale-independent title comparison: case/diacritic/whitespace
    /// insensitive, so "Övriga utgifter" and "övriga  utgifter" match.
    public static func titleMatches(_ a: String, _ b: String) -> Bool {
        DefaultCategoryDef.fold(a) == DefaultCategoryDef.fold(b)
    }

    /// Best default for a suggestion: an exact bank-category alias wins,
    /// then the first payee keyword that appears in the payee name.
    /// Returns nil when nothing recognisable matches (the caller then
    /// falls back to a plain new category).
    public static func matching(bankCategory: String?, payee: String, type: CategoryType) -> DefaultCategoryDef? {
        let candidates = all.filter { $0.type == type }
        if let bank = bankCategory, !bank.trimmingCharacters(in: .whitespaces).isEmpty {
            let folded = DefaultCategoryDef.fold(bank)
            if let hit = candidates.first(where: { $0.bankCategoryAliases.contains(folded) }) {
                return hit
            }
        }
        let foldedPayee = DefaultCategoryDef.fold(payee)
        guard !foldedPayee.isEmpty else { return nil }
        // Tokens are whole words split on non-alphanumerics, so a
        // short keyword like "if" or "sl" cannot match inside an
        // unrelated word, while "h&m" still matches by substring.
        let tokens = foldedPayee.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        func keywordMatches(_ keyword: String) -> Bool {
            if keyword.contains("&") || keyword.count > 3 { return foldedPayee.contains(keyword) }
            return tokens.contains(keyword)
        }
        return candidates.first { def in def.payeeKeywords.contains(where: keywordMatches) }
    }

    /// Catch-all default for a type, used when neither the bank
    /// category nor the payee is recognisable — so an unknown CSV
    /// still collapses into one category instead of one per payee.
    public static func generic(for type: CategoryType) -> DefaultCategoryDef? {
        def(forKey: type == .income ? "ovrig-inkomst" : "ovrigt")
    }

    /// Resolve the initial category for an imported suggestion. Existing
    /// categories are preferred, including defaults already in the budget;
    /// otherwise return the sentinel offered by the picker.
    public static func initialChoice(
        bankCategory: String?,
        payee: String,
        type: CategoryType,
        existing: [Category]
    ) -> UUID? {
        for candidate in [bankCategory, payee].compactMap({ $0 }) {
            if let match = existing.first(where: {
                $0.categoryType == type && titleMatches($0.title, candidate)
            }) {
                return match.id
            }
        }
        guard let def = matching(bankCategory: bankCategory, payee: payee, type: type)
                ?? generic(for: type) else { return nil }
        if let match = existing.first(where: {
            $0.categoryType == type && titleMatches($0.title, def.title)
        }) {
            return match.id
        }
        return sentinelID(forKey: def.key)
    }

    /// A fresh, empty category carrying the default's identity.
    public static func category(for def: DefaultCategoryDef) -> Category {
        Category(symbol: def.symbol, color: def.color, title: def.title,
                 subcategories: [Subcategory(name: "", value: 0)], categoryType: def.type)
    }

    /// Defaults of `type` not already present (folded-title match) in
    /// `existing` — used to avoid offering the same category twice.
    public static func missing(from existing: [Category], type: CategoryType) -> [DefaultCategoryDef] {
        all.filter { def in
            def.type == type && !existing.contains { titleMatches($0.title, def.title) }
        }
    }

    // MARK: - Picker sentinels

    /// Stable pseudo-UUIDs standing in for "create this default" in the
    /// import review picker, where every option is a `UUID?`. The
    /// 0xD3EF prefix never collides with a real `UUID()` in practice.
    public static func sentinelID(forKey key: String) -> UUID? {
        guard let index = all.firstIndex(where: { $0.key == key }) else { return nil }
        return UUID(uuidString: String(format: "D3EF0000-0000-0000-0000-%012x", index))
    }

    public static func defaultKey(forSentinel id: UUID) -> String? {
        let hex = String(id.uuidString.suffix(12))
        guard let index = Int(hex, radix: 16), all.indices.contains(index) else { return nil }
        return all[index].key
    }
}
