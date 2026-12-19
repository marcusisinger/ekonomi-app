#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import CircularProgress

struct SkatteView: View {
    private var skatteverket = Skatt()
    let settings: CalcSettings
    
    @State private var searchString = ""
    @State private var listSelection: String? = nil
    @State private var pickerOpen = false
    @FocusState private var searchFocused: Bool
    @State var dataSource: [String] = loadJson(filename: "kommuner")!
    var years: [Int] = Array((cur_year-5)...cur_year)
    
    // Hämtad skattetabell-info
    @State private var tabell: Int? = nil
    @State private var skattesats: Double = 0
    @State private var kommunalskatt: Double = 0
    @State private var landstingsskatt: Double = 0
    
    @Binding var skattekolumner: SkattekolumnRow?
    
    init(settings: CalcSettings, skattekolumner: Binding<SkattekolumnRow?>) {
        self.settings = settings
        self._skattekolumner = skattekolumner
    }
    
    /// Kommunlistan filtrerad på söksträngen (tom = alla)
    private var filtreradeKommuner: [String] {
        searchString.isEmpty
            ? dataSource
            : dataSource.filter { $0.localizedCaseInsensitiveContains(searchString) }
    }
    
    var body: some View {
        @Bindable var settings = settings
        
        ScrollView {
            VStack(spacing: 16) {
                
                // 1. Kommunsökare – allra överst, komprimerad tills den behövs
                VStack(spacing: 0) {
                    // Rubrik – tryck för att öppna/stänga listan
                    Button(action: {
                        withAnimation(.snappy(duration: 0.25)) {
                            pickerOpen.toggle()
                        }
                        searchFocused = pickerOpen
                    }) {
                        HStack(spacing: 12) {
                            Image(systemName: "building.columns")
                                .font(.title3)
                                .frame(width: 36, height: 36)
                                .background(
                                    Circle()
                                        .fill(listSelection == nil
                                              ? Color(.systemGray5)
                                              : Color.accentColor.opacity(0.15))
                                )
                                .foregroundStyle(listSelection == nil ? Color.secondary : Color.accentColor)
                            
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Kommun")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                if let kommun = listSelection {
                                    Text(kommun)
                                        .font(.subheadline.weight(.semibold))
                                } else {
                                    Text("Välj kommun…")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            
                            Spacer()
                            
                            if let tabell = tabell, tabell > 0, listSelection != nil {
                                Text("tabell \(tabell)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(Color(.systemGray5)))
                            }
                            
                            Image(systemName: "chevron.down")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .rotationEffect(.degrees(pickerOpen ? 180 : 0))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Kommunväljare")
                    .accessibilityValue(listSelection.map { "Vald: \($0)" } ?? "Ingen kommun vald")
                    .accessibilityHint(pickerOpen ? "Stänger listan" : "Öppnar listan med kommuner")
                    
                    if pickerOpen {
                        VStack(spacing: 10) {
                            // Sökfält
                            HStack(spacing: 8) {
                                Image(systemName: "magnifyingglass")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                TextField("Sök kommun…", text: $searchString)
                                    .font(.subheadline)
                                    .autocorrectionDisabled()
                                    .submitLabel(.search)
                                    .focused($searchFocused)
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 40)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(Color(.systemGray6))
                            )
                            
                            // Kommunlista
                            ScrollView {
                                LazyVStack(alignment: .leading, spacing: 1) {
                                    ForEach(filtreradeKommuner, id: \.self) { kommun in
                                        Button {
                                            listSelection = kommun
                                            searchString = ""
                                            searchFocused = false
                                            withAnimation(.snappy) { pickerOpen = false }
                                        } label: {
                                            HStack {
                                                Text(kommun)
                                                    .font(.subheadline)
                                                    .fontWeight(kommun == listSelection ? .semibold : .regular)
                                                    .frame(maxWidth: .infinity, alignment: .leading)
                                                if kommun == listSelection {
                                                    Image(systemName: "checkmark")
                                                        .font(.caption.weight(.bold))
                                                        .foregroundStyle(Color.accentColor)
                                                }
                                            }
                                            .padding(.vertical, 8)
                                            .padding(.horizontal, 10)
                                            .background(
                                                RoundedRectangle(cornerRadius: 8)
                                                    .fill(kommun == listSelection ? Color.accentColor.opacity(0.12) : .clear)
                                            )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    
                                    if filtreradeKommuner.isEmpty {
                                        Text("Hittades ingen kommun som matchar \"\(searchString)\"")
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 24)
                                    }
                                }
                                .padding(2)
                            }
                            .frame(height: 240)
                        }
                        .padding(.top, 12)
                        .padding([.horizontal, .bottom], 14)
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemGroupedBackground)))
                
                // 2. SkattekolumnRow
                HStack {
                    Text("Kolumn:").bold().frame(width:75, alignment: .leading)
                    Picker(selection: $settings.kolumn, label: Text("")) {
                        ForEach(1...6, id: \.self) { kolumn in
                            Text("\(kolumn)").tag(kolumn)
                        }
                    }.pickerStyle(.segmented)
                }
                .popoverTip(KolumnTip())
                
                HStack {
                    Text("År:").bold().frame(width:75, alignment: .leading)
                    Spacer()
                    Picker(selection: $settings.år, label: Text("")) {
                        ForEach(years, id: \.self) { year in
                            Text(String(year)).tag(year)
                        }
                    }.pickerStyle(.segmented)
                }
                
                // 3. Detaljerad vy – vad tabellen ger
                summaryCard
            }
            .padding()
        }
        .onAppear {
            // Återställ sparad kommun efter appstart (refetch sker via onChange)
            if listSelection == nil && settings.kommun != "" {
                listSelection = settings.kommun
            }
        }
        .onChange(of: settings.år) { _, _ in
            refetch()
        }
        .onChange(of: settings.kyrka) { _, _ in
            refetch()
        }
        .onChange(of: listSelection) { _, _ in
            searchString = ""
            refetch()
        }
    }
    
    // MARK: - Sammanfattning
    
    @ViewBuilder
    private var summaryCard: some View {
        if let kolumner = skattekolumner, let tabell = tabell, tabell > 0 {
            let totalSats = settings.kyrka ? skattesats : (kommunalskatt + landstingsskatt)
            let kyrkoavgift = max(0, skattesats - kommunalskatt - landstingsskatt)
            let salary = 100 * Int(Double(settings.salary) / 100) // avrundat till 100 kr, som i övriga appen
            let skatt = salary > 0 ? skatteverket.getSkatt(lön: salary, kolumn: settings.kolumn, skattekolumner: kolumner) : 0
            
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Total skattesats")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(String(format: "%.1f %%", totalSats))
                        .font(.title2).bold()
                }
                
                if settings.kyrka {
                    Text("Kommunal \(String(format: "%.1f", kommunalskatt)) %  ·  Landsting \(String(format: "%.1f", landstingsskatt)) %  ·  Kyrka \(String(format: "%.1f", kyrkoavgift)) %")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Kommunal \(String(format: "%.1f", kommunalskatt)) %  ·  Landsting \(String(format: "%.1f", landstingsskatt)) % (exkl. kyrkoavgift)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                
                if salary > 0 {
                    Divider()
                    HStack {
                        Text("Skatt på \(kr(salary)) kr/mån, kolumn \(settings.kolumn)")
                        Spacer()
                        Text("\(kr(skatt)) kr").bold()
                    }
                    .font(.callout)
                }
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemGroupedBackground)))
            .padding(.bottom, 10)
        }
    }
    
    // MARK: - Hämtning
    
    private func refetch() {
        guard let kommun = listSelection else { return }
        Task {
            let (tabellnr, sats, komm, lant, _) = try await skatteverket.getSkattetabell(
                kommun: kommun,
                kyrka: settings.kyrka,
                år: settings.år)
            settings.kommun = kommun
            tabell = tabellnr
            skattesats = sats
            kommunalskatt = komm
            landstingsskatt = lant
            if tabellnr > 0 {
                skattekolumner = try await skatteverket.getSkattekolumner(tabell: tabellnr, år: settings.år)
            } else {
                skattekolumner = nil
            }
        }
    }
    
    private func kr(_ amount: Int) -> String {
        formatter.string(from: NSNumber(value: amount)) ?? "0"
    }
}

struct SkatteView_Preview: PreviewProvider {
    static var previews: some View {
        VStack {
            SkatteView(settings: CalcSettings(),
                       skattekolumner: .constant(SkattekolumnRow(next: "", resultCount: 0, offset: 0, limit: 0, queryTime: 0, results: [])))
        }
    }
}

#endif
