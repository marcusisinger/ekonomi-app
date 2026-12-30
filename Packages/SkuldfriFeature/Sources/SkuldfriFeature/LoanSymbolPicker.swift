#if canImport(SwiftUI)
import SwiftUI
import EconomyKit
import SkuldfriCore

struct SymbolPicker: View {
    @Binding var loan: Loan
    @State private var selectedColor: Color = ColorOptions.default
    @Environment(\.dismiss) private var dismiss
    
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
            
            SymbolCatalogView(symbol: $loan.symbol, tint: selectedColor)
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
