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

            title = EconomyLocale.isSwedish ? "Välkommen till Riksdaler" : "Welcome to Riksdaler"
            items = [
                OnboardingItem(
                    image: "fireworks", 
                    text: EconomyLocale.isSwedish ? "Kul att du hittat hit! Riksdaler samlar huskunnets ekonomi i en app." : "Great to see you here! Riksdaler brings your household finances together in one app.", 
                    accentColor: Color.blue),
                OnboardingItem(
                    image: "lightbulb.max", 
                    text: EconomyLocale.isSwedish ? "Appen har fyra flikar: Lön (räkna ut lön efter skatt), Föräldrapenning (planera dagar och se vad du får), Budget (hushållsbudget med kategorier) och Lån (räkna på lån och se när ni blir skuldfria). Ändra på parametrarna för att se förändringen direkt." : "The app has four tabs: Salary (calculate pay after tax), Parental Leave (plan days and see what you get), Budget (household budget with categories) and Loans (work on loans and see when you are debt-free). Change the settings to see the effect right away.", 
                    accentColor: Color.yellow),
                OnboardingItem(
                    image: "exclamationmark.triangle", 
                    text: EconomyLocale.isSwedish ? "Observera att om ni väljer en omfattning mindre än 100%, så kan ni i verkligheten få mer än det belopp som visas då appen inte kan ta hänsyn till er deltidslön (det avdraget är specifikt för ert avtal och arbetsplats)." : "Note that if you choose a coverage below 100%, you may in reality receive more than the amount shown, because the app cannot account for your part-time salary (that deduction is specific to your agreement and workplace).", 
                    accentColor: Color.pink),
            ]
            extraText = ""
            buttonLabel = EconomyLocale.isSwedish ? "Fortsätt" : "Continue"
        case .features:
            // Same
            title = EconomyLocale.isSwedish ? "Funktioner" : "Features"
            items = [
                OnboardingItem(image: "banknote", text: EconomyLocale.isSwedish ? "Lön — räkna ut lön efter skatt och föräldrapenning" : "Salary — calculate pay after tax and parental leave pay", accentColor: Color.green), 
                OnboardingItem(image: "chart.pie", text: EconomyLocale.isSwedish ? "Budget — hushållsbudget med kategorier och länkade inkomster" : "Budget — household budget with categories and linked income", accentColor: Color.blue),
                OnboardingItem(image: "baby.carriage", text: EconomyLocale.isSwedish ? "Föräldrapenning — planera dagar i kalendern och se vad du får ut" : "Parental Leave — plan days in the calendar and see what you get", accentColor: Color.orange),
                OnboardingItem(image: "checkmark.seal", text: EconomyLocale.isSwedish ? "Lån — amortera lån och se när skulden är borta" : "Loans — repay loans and see when the debt is gone", accentColor: Color.yellow),
                OnboardingItem(image: "gearshape", text: EconomyLocale.isSwedish ? "Inställningar — kommun, kyrkoavgift och anslutningar" : "Settings — municipality, church tax and connections", accentColor: Color.pink)
            ]
            extraText = EconomyLocale.isSwedish ? "Appen gör anrop till offentliga API:er (skattetabeller och prisbasbelopp) och behöver därför internetanslutning för att fungera korrekt. Appen är inte ansluten till någon myndighet." : "The app calls public APIs (tax tables and the base amount) and therefore needs an internet connection to work correctly. The app is not connected to any authority."
            buttonLabel = EconomyLocale.isSwedish ? "Fortsätt" : "Continue"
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
