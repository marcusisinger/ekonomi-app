#if canImport(SwiftUI)
import SwiftUI
import EconomyKit


struct NewContentView: View {    
    var settings: CalcSettings
    @State var skattekolumner: SkattekolumnRow? = nil
    
    var body: some View {
        TabView() {
            SkatteView(settings: settings, skattekolumner: $skattekolumner)
                .tabItem { 
                Image(systemName: "scroll")
                Text("Skatt") 
            }.tag(1)
            VStack{
                SalaryInput2(settings: settings, skattekolumner: skattekolumner)
            }.tabItem {
                Image(systemName: "banknote")
                Text("Lön") 
            }.tag(2)
            FkassaView(settings: settings).tabItem { 
                Image(systemName: "stroller")
                Text("Föräldrapenning") 
            }.tag(3)
        }
    }    
    
}


struct NewContentView_Previews: PreviewProvider {
    static var previews: some View {
        NewContentView(settings: CalcSettings())
    }
}

#endif
