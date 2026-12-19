#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import Combine
import Foundation
import SwiftUIKit
import Charts

var animation: Animation {
    Animation.linear
}

struct Kommuner: Codable {
    let lista: [String]
}

// load json response from rest api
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

let formatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.groupingSize = 3
    formatter.groupingSeparator = " "
    formatter.zeroSymbol = ""
    formatter.allowsFloats = false
    return formatter
}()

struct ContentView: View {    
    private var skatteverket = Skatt()
    private var fkassa = Fkassa()
    @AppStorage("kolumn") var skattekolumn: Int = 1
    @State var dagarPerVecka1: Int = 7
    @State var dagarPerVecka2: Int = 7
    @State var omfattning1: Int = 100
    @State var omfattning2: Int = 100
    @State var kyrka1: Bool = false
    @State var kyrka2: Bool = false
    @State var fack1: Bool = false
    @State var fack2: Bool = false
    @State private var salary1: Int = 0
    @State private var salary2: Int = 0
    @AppStorage("kommun") private var kommun: String = ""
    @State var shake = false
    @FocusState private var lön1IsFocused: Bool
    @FocusState private var lön2IsFocused: Bool
    @AppStorage("show2ndPerson") private var show2ndPerson = true
    @AppStorage("showFkassa") private var showFkassa = true
    @AppStorage("year") private var inkomstår: Int = cur_year
    @State private var dagslön1 = 0
    @State private var dagslön2 = 0
    @State private var isShowingInspector = false
    @State var result: [ResultRow] = []
    @State var dataSource: [String] = loadJson(filename: "kommuner")!
    @State var penning: Föräldrapenning = Föräldrapenning()
    @State var skatteinfo: SkatteInfo = SkatteInfo()
    var years: [Int] = []
    // Tips
    private let kolumnTip = KolumnTip()
    
    var uniqueKey: String {
        UUID().uuidString
    }   
    
    // This is the init of contentview
    init () {
        //dataSource = loadJson(filename: "kommuner")!
        print("init")
        for y in stride(from: cur_year, to: cur_year-5, by: -1) {
            years.append(y)    
        }
    }
    
    var body: some View {        
        NavigationStack { 
            //Rectangle().frame(width: 0, height: 10)
            VStack { // this is to center content in view
                
                SalaryInput(salary: $salary1, lönIsFocused: _lön1IsFocused, kyrka: $kyrka1, fack: $fack1, showFkassa: $showFkassa, dagarPerVecka: $dagarPerVecka1, omfattning: $omfattning1, secondPerson: false).padding(.bottom, 10)
                //Divider().padding()
                if (show2ndPerson)
                {
                    SalaryInput(salary: $salary2, lönIsFocused: _lön2IsFocused, kyrka: $kyrka2, fack: $fack2, showFkassa: $showFkassa, dagarPerVecka: $dagarPerVecka2, omfattning: $omfattning2, secondPerson: true).padding(.bottom, 10)
                    //Divider().padding()
                }
                //Spacer()
                
                VStack {
                    HStack{       
                        Text("Skatt:").bold()
                        
                        Picker(selection: $skattekolumn, label: Text("")) {
                            Text("Kolumn 1").tag(1)
                            Text("Kolumn 2").tag(2)
                            Text("Kolumn 3").tag(3)
                            Text("Kolumn 4").tag(4)
                            Text("Kolumn 5").tag(5)
                            Text("Kolumn 6").tag(6)
                        }
                        .popoverTip(kolumnTip)
                        
                        Text("År:").bold()
                        Picker(selection: $inkomstår, label: Text("")) {
                            ForEach(years, id: \.self) { year in
                                Text(String(year)).tag(String(year))
                            }
                        }
                    }
                }
                .fixedSize()
                .frame(width:310)           
                .padding(8)
                //.overlay(RoundedRectangle(cornerRadius: 8)
                //.stroke(Color.gray.opacity(0.3), lineWidth: 2))
                
                HStack{  
                    
                    Button(action: {
                        salary1 = 0
                        salary2 = 0
                        
                        penning = Föräldrapenning()
                        result = []
                    }, label: {
                        Text("Rensa")
                            .foregroundStyle(.pink).bold()                        .frame(width:50)
                    })
                    .zIndex(0)
                    .buttonStyle(.bordered)
                    .padding(.trailing, 25)
                    
                    Button(action: {
                        print("Button pressed!")
                        KyrkaTip.alreadyDiscovered = true
                        FackTip.alreadyDiscovered = true
                        if (kommun == "")
                        {
                            shake = true
                            return
                        }
                        else
                        {
                            result = []
                            isShowingInspector = true
                            lön1IsFocused = false
                            lön2IsFocused = false
                        }
                        print(kommun.uppercased())
                        skatteinfo.kommun = kommun
                        Task {
                            // Hämta skatt
                            if (salary1 > 0)
                            {
                                // Hämta skattetabell
                                let tabellnr: Int
                                let skattesats, kommunalskatt, landstingsskatt, begravning: Double
                                (tabellnr, skattesats, kommunalskatt, landstingsskatt, begravning) = try await skatteverket.getSkattetabell(kommun: kommun, kyrka: kyrka1, år: inkomstår)
                                print("Skattetabell: \(tabellnr)")
                                skatteinfo.tabell = tabellnr
                                skatteinfo.kolumn = skattekolumn
                                skatteinfo.skattesats = skattesats
                                skatteinfo.kommunalskatt = kommunalskatt
                                skatteinfo.landstingsskatt = landstingsskatt
                                skatteinfo.begravningsavgift = begravning
                                let skatt1 = try await skatteverket.getSkattFromKolumn(tabell: tabellnr, lön: salary1, år: inkomstår, kolumn: skattekolumn)
                                print("Skatt på lön: \(skatt1)")
                                let netto1 = salary1 - skatt1
                                print("Lön efter skatt: \(netto1)")
                                let proc1 = 100.0 * Double(skatt1) / Double(salary1)
                                let (utbetalning1, dagslön1) = try await fkassa.getUtbetalning(lön: salary1, dagar: dagarPerVecka1, omfattning: omfattning1, facklig: fack1, år: inkomstår)
                                print("fkassa \(utbetalning1)")
                                
                                let månader1 = 195.0 / Double(dagarPerVecka1) / (Double(omfattning1) / 100.0) / 4.34
                                
                                self.result += [ResultRow(name: "person.fill", brutto: salary1, netto: netto1)]
                                
                                penning.netto1 = netto1
                                penning.skatt1 = skatt1
                                penning.proc1 = proc1
                                penning.utbetalning1 = utbetalning1
                                penning.månader1 = månader1
                                penning.dagslön1 = dagslön1
                            }
                            
                            if (salary2 > 0)
                            {
                                // Hämta skattetabell
                                let tabellnr: Int
                                (tabellnr, _, _, _, _) = try await skatteverket.getSkattetabell(kommun: kommun, kyrka: kyrka2, år: inkomstår)
                                print("Skattetabell: \(tabellnr)")
                                let skatt2 = try await skatteverket.getSkattFromKolumn(tabell: tabellnr, lön: salary2, år: inkomstår, kolumn: skattekolumn)
                                print("Skatt på lön: \(skatt2)")
                                let netto2 = salary2 - skatt2
                                print("Lön efter skatt: \(netto2)")
                                let proc2 = 100.0 * Double(skatt2) / Double(salary2)
                                
                                let (utbetalning2, dagslön2) = try await fkassa.getUtbetalning(lön: salary2, dagar: dagarPerVecka2, omfattning: omfattning2, facklig: fack2, år: inkomstår)
                                print(utbetalning2)
                                
                                let månader2 = 195.0 / Double(dagarPerVecka2) / (Double(omfattning2) / 100.0) / 4.34
                                
                                self.result += [ResultRow(name: "person.2.fill", brutto: salary2, netto: netto2)]
                                penning.netto2 = netto2
                                penning.skatt2 = skatt2
                                penning.proc2 = proc2
                                penning.utbetalning2 = utbetalning2
                                penning.månader2 = månader2
                                penning.dagslön2 = dagslön2
                            }
                        }
                    }, label: {
                        Text("Beräkna").fontWeight(/*@START_MENU_TOKEN@*/.bold/*@END_MENU_TOKEN@*/)
                    }
                    )
                    .zIndex(0)
                    .buttonStyle(.bordered)
                    .frame(height:50)
                    
                    Button(action: {
                        isShowingInspector.toggle()
                    }, label:{ 
                        Text(isShowingInspector ? "Göm" : "Visa")
                            .foregroundStyle(result.isEmpty ? .gray : .primary)
                            .bold()                        
                            .frame(width:50)
                    }
                    )
                    .padding(.leading, 25)
                    .buttonStyle(.bordered)
                    .disabled(result.isEmpty)
                }.frame(maxWidth: 370)
                
                //Spacer()
            } // Vstack
            //.navigationTitle("Föräldrapenning").padding(.vertical, 10)
            //.navigationBarTitleDisplayMode(.automatic) 
            // Result
            .inspector(isPresented: $isShowingInspector) {
                Text("Resultat").font(.title2).frame(height:60, alignment: .center)
                
                ResultOutput(
                    result: $result, 
                    showFkassa: $showFkassa,
                    show2ndPerson: $show2ndPerson, 
                    penning: $penning,
                    skatteinfo: $skatteinfo
                )
            }
            .toolbar {
                
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Klar") {
                        lön1IsFocused = false
                        lön2IsFocused = false
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Toggle(isOn: $showFkassa) {
                        Image(systemName: showFkassa ? "stroller.fill" : "stroller")
                            .foregroundColor(.primary)
                    }
                    .padding(5)
                    .onChange(of: showFkassa) {
                        if (showFkassa == false)
                        {
                            salary2 = 0
                            
                        }
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Picker(selection: $kommun, label: Text("Välj kommun")) {
                        if kommun == "" {
                            Text("Välj kommun").tag("")
                            
                        }
                        
                        ForEach(dataSource, id: \.self) { opt in
                            Text(String(opt)).tag(String(opt))
                        }
                    }
                    .shake($shake)
                    .zIndex(1)
                    
                }
                
                ToolbarItem(placement: .navigationBarLeading) {
                    Toggle(isOn: $show2ndPerson) {
                        Image(systemName: show2ndPerson ? "person.2.fill" : "person.2")
                            .foregroundColor(.primary)
                    }
                    .padding(5)
                    .onChange(of: show2ndPerson) {
                        if (show2ndPerson == false)
                        {
                            salary2 = 0
                        }
                    }
                }
            }
        }
    }
    
    func formatteraSumma(summa: Int, per: String = "mån") -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        formatter.groupingSize = 3
        return String("\(formatter.string(for: summa) ?? "0") kr/\(per)")
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}

#endif
