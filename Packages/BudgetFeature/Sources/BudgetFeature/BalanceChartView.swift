#if canImport(SwiftUI)
import SwiftUI
import Charts
import EconomyKit

/// Donut/pie charts, ported from budget-app's BalanceView.
struct BalanceView: View {
    @Environment(\.dismiss) private var dismiss
    let category: Category?
    let categories: [Category]?

    var body: some View {
        if let cats = categories {
            Text(EconomyLocale.isSwedish ? "Utgifter" : "Expenses").font(.title)
            Chart(cats) { cat in
                SectorMark(
                    angle: .value(
                        Text(verbatim: cat.title),
                        Double(abs(cat.sum))
                    ),
                    innerRadius: .ratio(0.8),
                    angularInset: 2
                )
                .cornerRadius(5)
                .foregroundStyle(
                    by: .value(
                        Text(verbatim: cat.title).font(.title),
                        cat.title
                    )
                )
            }
            .frame(height: 280)
            .padding(.top, 8)
            .chartBackground { proxy in
                GeometryReader { geo in
                    let frame = geo[proxy.plotFrame!]
                    VStack {
                        Text(EconomyLocale.isSwedish ? "Totalt" : "Total")
                            .font(.callout)
                        Text("\(categories!.reduce(0) { $0 + abs($1.sum) } ) kr")
                            .font(.title2.bold())
                    }
                    .position(x: frame.midX, y: frame.midY)
                }
            }
        }

        if let subcats = category?.subcategories.filter({ !$0.onParentalLeave && !$0.name.isEmpty }), let sum = category?.sum, !subcats.isEmpty {
            Text(category?.title ?? "").font(.title)
            Chart(subcats) { subcat in
                SectorMark(
                    angle: .value(
                        Text(verbatim: subcat.name),
                        Double(abs(subcat.value)) / Double(abs(sum))
                    ),
                    angularInset: 1
                )
                .cornerRadius(3)
                .foregroundStyle(
                    by: .value(
                        Text(verbatim: subcat.name).font(.title),
                        subcat.name
                    )
                )
            }
        }

    }
}
#endif