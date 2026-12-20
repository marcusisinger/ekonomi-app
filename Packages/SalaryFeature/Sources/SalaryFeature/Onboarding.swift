#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

enum OnboardingType {
    case start, features
} 

struct OnboardingViewModel {
    let title: String
    let items: [OnboardingItem]
    let extraText: String?
    let buttonLabel: String
    
    init(type: OnboardingType) {
        switch type {
        case .start:
            // Assign values here

            title = "Välkommen till Riksdaler"
            items = [
                OnboardingItem(
                    image: "fireworks", 
                    text: "Kul att du hittat hit! Riksdaler samlar huskunnets ekonomi i en app.", 
                    accentColor: Color.blue),
                OnboardingItem(
                    image: "lightbulb.max", 
                    text: "Appen har fyra flikar: Lön (räkna ut lön efter skatt), Föräldrapenning (planera dagar och se vad du får), Budget (hushållsbudget med kategorier) och Lån (räkna på lån och se när ni blir skuldfria). Ändra på parametrarna för att se förändringen direkt.", 
                    accentColor: Color.yellow),
                OnboardingItem(
                    image: "exclamationmark.triangle", 
                    text: "Observera att om ni väljer en omfattning mindre än 100%, så kan ni i verkligheten få mer än det belopp som visas då appen inte kan ta hänsyn till er deltidslön (det avdraget är specifikt för ert avtal och arbetsplats).", 
                    accentColor: Color.pink),
            ]
            extraText = ""
            buttonLabel = "Fortsätt"
        case .features:
            // Same
            title = "Funktioner"
            items = [
                OnboardingItem(image: "banknote", text: "Lön — räkna ut lön efter skatt och föräldrapenning", accentColor: Color.green), 
                OnboardingItem(image: "chart.pie", text: "Budget — hushållsbudget med kategorier och länkade inkomster", accentColor: Color.blue),
                OnboardingItem(image: "baby.carriage", text: "Föräldrapenning — planera dagar i kalendern och se vad du får ut", accentColor: Color.orange),
                OnboardingItem(image: "checkmark.seal", text: "Lån — amortera lån och se när skulden är borta", accentColor: Color.yellow),
                OnboardingItem(image: "gearshape", text: "Inställningar — kommun, kyrkoavgift och anslutningar", accentColor: Color.pink)
            ]
            extraText = "Appen gör anrop till offentliga API:er (skattetabeller och prisbasbelopp) och behöver därför internetanslutning för att fungera korrekt. Appen är inte ansluten till någon myndighet."
            buttonLabel = "Fortsätt"
        }
    }
}

struct OnboardingItem {
    let id = UUID()
    let image: String
    let text: String
    let accentColor: Color
}

struct OnboardingListView: View {
    let items: [OnboardingItem]
    
    var body: some View {
        VStack(alignment: .leading) {
            ForEach(items, id: \.id) { item in
                HStack(alignment: .center) {
                    Image(systemName: item.image)
                        .foregroundColor(item.accentColor)
                        .padding()
                        .font(.title)
                    //.accessibility(hidden: true)
                    VStack(alignment: .leading) {
                        Text(item.text)
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }.padding([.leading, .trailing, .bottom])
        }
    }
}

struct OnboardingView: View {
    let model: OnboardingViewModel
    @Binding var dismissal: Bool
    
    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
                .edgesIgnoringSafeArea(.all)
            VStack {
                Text(model.title)
                    .font(.largeTitle)
                    .bold()
                    .padding(.top, 20)
                GeometryReader { geo in
                    ScrollView {
                        VStack {
                            OnboardingListView(items: model.items)
                            if let extraText = model.extraText {
                                Text(extraText)
                                    .font(.headline)
                                    .padding([.leading, .trailing, .bottom])
                                    .multilineTextAlignment(.leading)
                            }
                        }
                        .frame(minHeight: geo.size.height)
                        .frame(width: geo.size.width)
                    }
                }
                Button(action: {
                    print("dismissing")
                    dismissal = false
                }, label: {
                    Text(model.buttonLabel).bold().padding()
                })
                .frame(minWidth: 300)
                .background(Color(.systemBlue))
                .cornerRadius(15)
                .accentColor(.white)
                .padding([.bottom, .leading, .trailing])
            }
        }
    }
}

struct OnboardingStart_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingView(model: OnboardingViewModel(type: .start), dismissal: .constant(false))
    }
}

struct OnboardingFeatures_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingView(model: OnboardingViewModel(type: .features), dismissal: .constant(false))
    }
}

#endif
