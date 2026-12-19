#if canImport(SwiftUI)
import SwiftUI
import EconomyKit


struct NewContentView: View {    
    var settings: CalcSettings
    @State var skattekolumner: SkattekolumnRow? = nil
    // The original fkassa app used its own bottom TabView for these three
    // sections. Inside the consolidated app that would stack a second tab bar
    // on top of the main one, so they are shown as a segmented picker instead.
    @State private var section: Int = 2
    
    var body: some View {
        VStack(spacing: 0) {
            // Fixed at the top of the screen (safe-area aware): the picker row
            // plus a gearshape button that opens the global Settings screen.
            HStack(spacing: 12) {
                Picker("Section", selection: $section) {
                    Image(systemName: "scroll").tag(1)
                    Image(systemName: "banknote").tag(2)
                    Image(systemName: "stroller").tag(3)
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                Button {
                    SettingsRequester.shared.request()
                } label: {
                    Image(systemName: "gearshape")
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)

            switch section {
            case 1:
                SkatteView(settings: settings, skattekolumner: $skattekolumner)
            case 3:
                FkassaView(settings: settings)
            default:
                SalaryInput2(settings: settings, skattekolumner: skattekolumner)
            }
        }
        // Without this the content-sized VStack floats vertically centered
        // inside the TabView frame (no NavigationStack on this tab).
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }    
    
}


struct NewContentView_Previews: PreviewProvider {
    static var previews: some View {
        NewContentView(settings: CalcSettings())
    }
}

#endif
