#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

/// Lön module — salary calculator on top of the Skatteverket tax tables.
public struct SalaryView: View {
    @State private var salaryText = "30 000"
    @State private var tabellText = "71"
    @State private var år = Calendar(identifier: .gregorian).dateComponents([.year], from: .now).year ?? 2026
    @State private var kolumn = 1
    @State private var table: Skattekolumn?
    @State private var loading = false
    @State private var errorText: String?

    public init() {}

    private var salary: Int {
        Int(salaryText.replacingOccurrences(of: " ", with: "")) ?? 0
    }

    private var tax: Int? {
        guard let table else { return nil }
        return SalaryTax.amount(salary: salary, kolumn: kolumn, in: table)
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Månadsinkomst") {
                    TextField("Lön (kr)", text: $salaryText)
                        .keyboardType(.numberPad)
                    HStack {
                        TextField("Skattetabell", text: $tabellText)
                            .keyboardType(.numberPad)
                        Picker("Kolumn", selection: $kolumn) {
                            ForEach(1...7, id: \.self) { Text("Kol \($0)") }
                        }
                        .pickerStyle(.menu)
                    }
                    Picker("År", selection: $år) {
                        ForEach((år - 4)...år, id: \.self) { Text(String($0)) }
                    }
                    .pickerStyle(.menu)
                }

                Section {
                    Button {
                        fetch()
                    } label: {
                        HStack {
                            if loading { ProgressView() }
                            Text("Hämta skattetabell")
                        }
                    }
                    .disabled(loading || Int(tabellText) == nil)
                }

                if let errorText {
                    Section {
                        Text(errorText).foregroundStyle(.red)
                    }
                }

                if let tax {
                    Section("Resultat") {
                        LabeledContent("Skatt", value: "\(tax) kr/mån")
                        LabeledContent("Netto", value: "\(salary - tax) kr/mån")
                        LabeledContent("Tabell", value: "\(tabellText), \(String(år))")
                    }
                }
            }
            .navigationTitle("Lön")
        }
    }

    private func fetch() {
        guard let tabell = Int(tabellText) else { return }
        loading = true
        errorText = nil
        Task {
            do {
                table = try await SkattService.kolumner(tabell: tabell, år: år)
            } catch {
                table = nil
                errorText = "Kunde inte hämta tabellen. Kontrollera tabellnummer och år."
            }
            loading = false
        }
    }
}

#endif