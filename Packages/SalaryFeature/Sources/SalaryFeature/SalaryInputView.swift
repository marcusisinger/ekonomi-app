#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import SlidingRuler
import CircularProgress

struct SalaryInput: View {
    @Binding var salary: Int
    @FocusState var lönIsFocused: Bool
    @Binding var kyrka: Bool
    @Binding var fack: Bool
    @Binding var showFkassa: Bool
    @Binding var dagarPerVecka: Int
    @Binding var omfattning: Int
    var secondPerson: Bool
    
    
    var body: some View {
        VStack {
            HStack {
                HStack {
                    Image(systemName: secondPerson ? "person.2.fill" : "person.fill")
                 .imageScale(.medium)
                        .foregroundColor(.primary)
                  //      .frame(width: 25, height: 20, alignment: .leading)
                    TextField("Månadslön", value: self.$salary, formatter: formatter)
                        .bold()
                        .font(.system(size:20))
                        .multilineTextAlignment(TextAlignment.center)
                        .focused($lönIsFocused)
                        .keyboardType(.numberPad)
                        .onTapGesture {
                            lönIsFocused = false
                        }
                        
                    Text("kr").bold()
                }   
                .padding(10)
                .frame(width: 215)
                .overlay(RoundedRectangle(cornerRadius: 8)
                .stroke(Color.gray.opacity(0.3), lineWidth: 2))
                
                HStack {
                    Toggle(isOn: $kyrka) {
                        if (self.kyrka)
                        {
                            Image(systemName: "book.closed.fill")
                            .imageScale(.large)
                                .foregroundColor(.primary)
                                //.frame(width: 20, height: 20, alignment: .leading)
                        }
                        else
                        {
                            Image(systemName: "book.closed")
                            .imageScale(.large)
                                .foregroundColor(.primary)
                                //.frame(width: 20, height: 20, alignment: .leading)
                        }
                    }
                    .toggleStyle(.button)
                    InfoButton(title: "Kyrkoavgift", text: "Använd denna knapp om personen är medlem i svenska kyrkan.")
                    
                    if showFkassa {
                        Toggle(isOn: $fack) {
                            if (self.fack)
                            {
                                Image(systemName: "person.badge.shield.checkmark.fill")
                                .imageScale(.large)
                                    .foregroundColor(.primary)
                                    //.frame(width: 20, height: 20, alignment: .leading)
                            }
                            else
                            {
                                Image(systemName: "person.badge.shield.checkmark")
                                .imageScale(.large)
                                    .foregroundColor(.primary)
                                    //.frame(width: 20, height: 20, alignment: .leading)
                            }
                        }
                        .toggleStyle(.button)
                        InfoButton(title: "Föräldralön (10%)", text: "Slå på detta om personen får 10 % extra från arbetsgivaren i form av föräldralön.")
                    }
                    else {
                        Spacer()
                    }
                }
            }//.frame(height:75)
            .frame(width:310)           
            //.padding(8).overlay(RoundedRectangle(cornerRadius: 8)
            //.stroke(Color.gray.opacity(0.3), lineWidth: 2))
            
            if showFkassa {
                VStack
                {
                    HStack {
                        Text("Föräldrapenning ")
                            .offset(x:-20)
                            .font(.footnote)
                            .padding(.leading, 8)
                            .padding(.top, 5)
                            .bold()
                        Spacer()
                    }
                    HStack {
                        Picker(selection: $dagarPerVecka, label: Text("Dagar/v")) {
                            Text("7").tag(7)
                            Text("6").tag(6)
                            Text("5").tag(5)
                            Text("4").tag(4)
                            Text("3").tag(3)
                            Text("2").tag(2)
                            Text("1").tag(1)
                        }.pickerStyle(.segmented).padding(5)
                        Text("dagar/vecka").bold().font(.footnote)
                    }
                    HStack{
                        Picker(selection: $omfattning, label: Text("Uttag")) {
                            Text("8h").tag(100)
                            Text("6h").tag(75)
                            Text("4h").tag(50)
                            Text("2h").tag(25)
                            Text("1h").tag(12)
                        }.pickerStyle(.segmented).padding(5)
                        Text("per dag").bold().font(.footnote)
                    }
                }.fixedSize().frame(width:310)           
                    .padding(8)
                    //.overlay(RoundedRectangle(cornerRadius: 8)
                    //.stroke(Color.gray.opacity(0.3), lineWidth: 2))
            }
        }
    }
}

struct SalaryInput2 : View {
    private var skatteverket = Skatt()
    let settings: CalcSettings
    var skattekolumner: SkattekolumnRow?
    @State private var justAddedIncome = false
    @ObservedObject private var householdStore = HouseholdStore.shared
    /// Which household member this salary belongs to (persisted).
    @AppStorage("salaryPersonID") private var salaryPersonID = ""
    private var selectedMember: HouseholdMember? {
        householdStore.household.member(id: UUID(uuidString: salaryPersonID))
    }
    
    init(settings: CalcSettings, skattekolumner: SkattekolumnRow? = nil) {
        self.settings = settings
        self.skattekolumner = skattekolumner
    }
    
    // Lön avrundad till närmaste 100 kr, som i övriga appen
    private var roundedSalary: Int {
        100 * Int(Double(settings.salary) / 100)
    }

    private static let krFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = " "
        f.maximumFractionDigits = 0
        return f
    }()

    private func kr(_ value: Int) -> String { Self.krFormatter.string(from: NSNumber(value: value)) ?? "\(value)" }
    
    private var skatt: Int {
        guard let kolumner = skattekolumner, settings.salary > 0 else { return 0 }
        return skatteverket.getSkatt(lön: roundedSalary, kolumn: settings.kolumn, skattekolumner: kolumner)
    }

    /// Publishes the monthly net salary to the shared store (nil when unknown),
    /// so Budget and Skuldfri can reference it. Does not change this view's behavior.
    private func publishNetSalary() {
        guard skattekolumner != nil, settings.salary > 0 else {
            // In demo mode (-EkSeed) keep the seeded salary when tax tables aren't loaded.
            if EconomyStore.shared.demoSeeded { return }
            EconomyStore.shared.update { $0.netSalaryMonthly = nil }
            return
        }
        let net = roundedSalary - skatt
        EconomyStore.shared.update { $0.netSalaryMonthly = net }
    }
    
    // Slidern har ett minimum (10 000) men lönen kan vara 0 (okompilerad)
    private var salaryBinding: Binding<Double> {
        Binding(
            get: { Double(settings.salary == 0 ? 10_000 : settings.salary) },
            set: { settings.salary = Int($0) }
        )
    }
    
    var body: some View {
        @Bindable var settings = settings
        
        VStack {
            if !householdStore.household.members.isEmpty {
                Picker("Person", selection: $salaryPersonID) {
                    ForEach(householdStore.household.members) { member in
                        Text(member.name).tag(member.id.uuidString)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
            }
            
            HStack {
                if let kolumner = skattekolumner {
                    let tabellnrText = kolumner.results.first?.tabellnr ?? "--"
                    Text("\(settings.kommun), tabell \(tabellnrText)").bold()
                }
                else {
                    Text("Välj kommun i Inställningar")
                }
            }
            .padding(.horizontal)
            
            if skattekolumner != nil {
                
                CircularProgressView(
                    count: skatt, 
                    total: roundedSalary, 
                    progress: roundedSalary > 0 ? Double(roundedSalary - skatt) / Double(roundedSalary) : 0, 
                    fill: LinearGradient(gradient: Gradient(colors: [.green, .green]), startPoint: .leading, endPoint: .trailing), 
                    lineWidth: 7, 
                    showText: false).frame(width:40, height:40)
            }

            HStack {
                VStack {
                    Text("Månadslön")
                    Text("\(kr(roundedSalary)) kr").bold().font(.title).frame(width: 150)
                }.padding(.trailing, 10)
                
                if let _ = skattekolumner {
                    
                    VStack {
                        Text("Efter skatt")
                        Text("\(kr(roundedSalary - skatt)) kr").bold().font(.title).frame(width:150)
                    }.padding(.leading, 10)
                }
            }
            .frame(minHeight: 60)
            SlidingRuler(value: salaryBinding,
                         in: 10_000...250_000,
                         step: 5000,
                         snap: .none,
                         tick: .fraction,
                         formatter: NumberFormatter())
            .mask(
                LinearGradient(gradient: Gradient(colors: [Color.black.opacity(0), Color.black, Color.black, Color.black, Color.black, Color.black, Color.black.opacity(0)]), startPoint: .leading, endPoint: .trailing
                              ))
            .padding(10)
            .onAppear { publishNetSalary() }
            .onChange(of: roundedSalary) { _ in publishNetSalary() }
            .onChange(of: skatt) { _ in publishNetSalary() }

            // Add this salary as a decoupled household income in Budget:
            // the amount is snapshotted, so the ruler can move freely and
            // another income (e.g. a second earner) can be added next.
            Button {
                guard skattekolumner != nil, settings.salary > 0 else { return }
                let title = selectedMember.map {
                    EconomyLocale.isSwedish ? "Nettolön — \($0.name)" : "Net salary — \($0.name)"
                } ?? (EconomyLocale.isSwedish ? "Nettolön" : "Net salary")
                EconomyStore.shared.enqueueIncomeSnapshot(
                    .init(amount: roundedSalary - skatt, title: title))
                justAddedIncome = true
                Task { try? await Task.sleep(nanoseconds: 1_200_000_000); justAddedIncome = false }
            } label: {
                Label(justAddedIncome
                        ? (EconomyLocale.isSwedish ? "Tillagd i budget" : "Added to budget")
                        : (EconomyLocale.isSwedish ? "Lägg till inkomst i budget" : "Add income to budget"),
                      systemImage: justAddedIncome ? "checkmark.circle.fill" : "plus.circle")
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 14).padding(.vertical, 8)
            }
            .buttonStyle(.bordered)
            .disabled(skattekolumner == nil || settings.salary <= 0)
            .padding(.bottom, 12)
        }
    }
}

struct SalaryInput_Previews: PreviewProvider {
    static var previews: some View {
        VStack {
            SalaryInput(salary: .constant(10000), lönIsFocused: .init(), kyrka: .constant(true), fack: .constant(true), showFkassa: .constant(true), dagarPerVecka: .constant(7), omfattning: .constant(100), secondPerson: true)
        }
    }
}

struct SalaryInput_Previews2: PreviewProvider {
    static var previews: some View {
        VStack {
            SalaryInput2(settings: CalcSettings())
        }
    }
}

#endif
