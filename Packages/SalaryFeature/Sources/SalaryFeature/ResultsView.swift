#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import Charts

struct ResultOutput: View {
    @Binding var result: [ResultRow]
    @Binding var showFkassa: Bool
    @Binding var show2ndPerson: Bool
    @Binding var penning: Föräldrapenning
    @Binding var skatteinfo: SkatteInfo
    
    var body: some View {
        List {
            Section(header: Text("Lön")) {
                Grid {
                    GridRow {
                        Text("")
                        Text("Brutto")
                        Text("Netto")
                    }
                    .bold()
                    Divider()
                    ForEach(result) { res in
                        GridRow {
                            Image(systemName: res.name )
                            Text(res.brutto, format: .currency(code: "SEK").precision(.fractionLength(0))).font(.title3)
                            Text(res.netto, format: .currency(code: "SEK").precision(.fractionLength(0))).font(.title3)
                        }
                        if res != result.last {
                            Divider()
                        }
                    }
                }
            }
            if showFkassa {
                Section(header: Text("Föräldrapenning"),                     footer: Text("Värdena ovan är per månad efter skatt.")
                ) {
                    Grid {
                        GridRow {
                            Text("").font(.footnote)
                            Text("Lön")
                            Text("Fkassa")
                        }
                        .bold()
                        Divider()
                        GridRow {
                            Image(systemName: "person.fill")
                            Text(penning.netto1, format: .currency(code: "SEK").precision(.fractionLength(0))).font(.title3)
                            Text(penning.utbetalning1, format: .currency(code: "SEK").precision(.fractionLength(0))).font(.title3)
                        }
                        if show2ndPerson {
                            Divider()
                            GridRow {
                                Image(systemName: "person.2.fill")
                                Text(penning.netto2, format: .currency(code: "SEK").precision(.fractionLength(0))).font(.title3)
                                Text(penning.utbetalning2, format: .currency(code: "SEK").precision(.fractionLength(0))).font(.title3)
                            }
                        }
                    }
                }
                
                if show2ndPerson {
                    Section(header: Text("En typisk månad"),                     footer: Text("Värdena ovan är efter skatt")
                    ) {
                        
                        //Text("En typisk månad").bold().padding(.vertical, 5)
                        HStack {
                            Text("Om ni båda jobbar:")
                            Spacer()
                            Text(penning.netto1 + penning.netto2, format: .currency(code: "SEK").precision(.fractionLength(0))).font(.title3).frame(alignment: .leading)
                        }.padding(.bottom, 2)
                        HStack {
                            Text("Om \(Image(systemName: "person")) är hemma:")
                            Spacer()
                            Text(penning.utbetalning1 + penning.netto2, format: .currency(code: "SEK").precision(.fractionLength(0))).font(.title3).frame(alignment: .leading)
                        }.padding(.bottom, 2)
                        HStack {
                            Text("Om \(Image(systemName: "person.2")) är hemma:")
                            Spacer()
                            Text(penning.utbetalning2 + penning.netto1, format: .currency(code: "SEK").precision(.fractionLength(0))).font(.title3).frame(alignment: .leading)
                        }.padding(.bottom, 2)
                        HStack {
                            Text("Om båda är hemma:")
                            Spacer()
                            Text(penning.utbetalning1 + penning.utbetalning2, format: .currency(code: "SEK").precision(.fractionLength(0))).font(.title3).frame(alignment: .leading)
                        }.padding(.bottom, 2)
                    }
                }
                
                Section(header: Text("Föräldradagar")) {
                    Grid {
                        GridRow {
                            Image(systemName: "person.fill")
                            Text("dagar räcker i") 
                            Text( String(format: "%.1f mån", penning.månader1 ))
                        }.bold().padding(.vertical, 3)
                        if show2ndPerson
                        {
                            Divider()
                            GridRow {
                                Image(systemName: "person.2.fill")
                                Text("dagar räcker i") 
                                Text( String(format: "%.1f mån", penning.månader2 ))
                            }.bold().padding(.vertical, 3)
                        }
                    }
                }
            }
            Section(header: Text("Skatt")) {
                var data1: [(type: String, amount: Int)] {
                    [(type: "netto", amount: penning.netto1),
                     (type: "skatt", amount: penning.skatt1)
                    ]
                }
                
                Text("I \(skatteinfo.kommun) har man en skattesats på \(Text( String(format: "%.2f", skatteinfo.skattesats))) %, varav \(Text( String(format: "%.2f", skatteinfo.kommunalskatt))) % är kommunalskatt och \(Text( String(format: "%.2f", skatteinfo.landstingsskatt))) % är landstingsskatt.")
                
                Text("\(Image(systemName: "person.fill")) betalar efter \(penning.proc1 < skatteinfo.skattesats ? "avdrag" : "pålägg") \(Text( String(format: "%.2f", penning.proc1))) % av lönen i skatt.")
                
                if show2ndPerson {
                    Text("\(Image(systemName: "person.2.fill")) betalar efter \(penning.proc2 < skatteinfo.skattesats ? "avdrag" : "pålägg") \(Text( String(format: "%.2f", penning.proc2))) % av lönen i skatt.")
                }
                 
                HStack {
                    
                    Chart(data1, id: \.type) { dataItem in
                        SectorMark(angle: .value("Type", dataItem.amount),
                                   innerRadius: .ratio(0.5),
                                   angularInset: 1.5)
                        .cornerRadius(5)
                        .opacity(dataItem.type == "skatt" ? 1 : 0.5)
                    }.chartBackground { proxy in
                        Image(systemName: "person.fill")
                    }
                    if show2ndPerson {
                        var data2: [(type: String, amount: Int)] {
                            [(type: "netto", amount: penning.netto2),
                             (type: "skatt", amount: penning.skatt2)
                            ]
                        }
                        Chart(data2, id: \.type) { dataItem in
                            SectorMark(angle: .value("Type", dataItem.amount),
                                       innerRadius: .ratio(0.5),
                                       angularInset: 1.5)
                            .cornerRadius(5)
                            .opacity(dataItem.type == "skatt" ? 1 : 0.5)
                        }.chartBackground { proxy in
                            Image(systemName: "person.2.fill")
                        }
                    }
                }
            }
        } // List
        .presentationDetents([.medium, .large])
    }
    
}

struct ResultsView_Previews: PreviewProvider {
    static var previews: some View {
        ResultOutput(
            result: .constant([
                ResultRow(name: "person", brutto: 22_000, netto: 10_000),ResultRow(name: "person.2", brutto: 20_000, netto: 10_000)
            ]),
            showFkassa: .constant(true),
            show2ndPerson: .constant(true),
            penning: .constant(
                Föräldrapenning(
                    netto1: 10_000,
                    netto2: (15_000),
                    skatt1: (4000),
                    skatt2: (2000),
                    proc1: (22.5),
                    proc2: (25.6),
                    utbetalning1: (7_000),
                    utbetalning2: (9_000),
                    månader1: (12),
                    månader2: (12)
                )
            ),
            skatteinfo: .constant(SkatteInfo(kommun: "Lund", tabell: 34, kolumn: 1))
        )
    }
}


#endif
