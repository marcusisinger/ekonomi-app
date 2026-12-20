#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

enum OnboardingType {
    case start
} 

struct OnboardingViewModel {
    let title: String
    let items: [OnboardingItem]
    let topText: String? 
    let bottomText: String?
    let buttonLabel: String
    
    init(type: OnboardingType) {
        switch type {
        case .start:
            let sv = EconomyLocale.isSwedish
            title = sv ? "Välkommen till Riksdaler" : "Welcome to Riksdaler"
            topText = sv ? "Riksdalers lånedel hjälper dig räkna på befintliga och nya lån för att se de faktiska kostnaderna." : "The loans section helps you calculate existing and new loans to see their actual costs."
            items = [
                OnboardingItem(image: "house", text: sv ? "Räkna på bolån med handpenning och skatteavdrag" : "Calculate home loans with down payment and tax deduction", accentColor: Color.blue),
                OnboardingItem(image: "car", text: sv ? "Räkna på billån med annuitet och restskuld" : "Calculate car loans with annuity and balloon payment", accentColor: Color.yellow),
                OnboardingItem(image: "percent", text: sv ? "Se hur räntan påverkar månadskostnaden" : "See how interest affects your monthly cost", accentColor: Color.pink),
                OnboardingItem(image: "brain.head.profile", text: sv ? "Blicka framåt och se när du kan bli skuldfri" : "Look ahead and see when you can become debt-free", accentColor: Color.green)
            ]
            bottomText = nil
            buttonLabel = sv ? "Börja" : "Get started"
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
                        .frame(width: 60)
                    //.accessibility(hidden: true)
                    Text(item.text)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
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
                            if let extraText = model.topText {
                                Text(extraText)
                                    .font(.headline)
                                    .padding([.leading, .trailing, .bottom])
                                    .multilineTextAlignment(.leading)
                            }
                            OnboardingListView(items: model.items)
                            if let extraText = model.bottomText {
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
                    Text(model.buttonLabel).fontWeight(.bold).padding()
                })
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

#endif
