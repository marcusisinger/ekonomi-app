#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import SkuldfriCore

struct SymbolPicker: View {
    @Binding var loan: Loan
    @State private var selectedColor: Color = ColorOptions.default
    @Environment(\.dismiss) private var dismiss
    @State private var symbolNames = CategorySymbols.symbolNames
    @State private var searchInput = ""
    
    var columns = Array(repeating: GridItem(.flexible()), count: 6)
    
    var body: some View {
        VStack {
            HStack {
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text(EconomyLocale.isSwedish ? "Klar" : "Done")
                }
                .padding()
            }
            HStack {
                Image(systemName: loan.symbol)
                    .font(.title)
                    .imageScale(.large)
                    .foregroundColor(selectedColor)
                
            }
            .padding()
            
            HStack {
                ForEach(ColorOptions.all, id: \.self) { color in
                    Button {
                        selectedColor = color
                        loan.color = color.rgbaColor
                    } label: {
                        Circle()
                            .foregroundColor(color)
                    }
                }
            }
            .padding(.horizontal)
            .frame(height: 40)
            
            Divider()
            
            ScrollView {
                LazyVGrid(columns: columns) {
                    ForEach(symbolNames, id: \.self) { symbolItem in
                        Button {
                            loan.symbol = symbolItem
                        } label: {
                            Image(systemName: symbolItem)
                                .imageScale(.large)
                                .foregroundColor(selectedColor)
                                .padding(5)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .drawingGroup()
            }
            ProSymbolPicker(symbol: $loan.symbol, tint: selectedColor)
                .padding(.top, 16)
        }
        .onAppear {
            selectedColor = Color(loan.color)
        }
    }
}

struct SFSymbolBrowser_Previews: PreviewProvider {
    static var previews: some View {
        SymbolPicker(loan: .constant(Loan.example))
    }
}

#endif
