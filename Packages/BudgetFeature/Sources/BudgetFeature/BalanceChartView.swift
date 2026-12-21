#if canImport(SwiftUI)
import SwiftUI
import Charts
import EconomyKit

/// Donut/pie charts, ported from budget-app's BalanceView.
struct BalanceView: View {
    @Environment(\.dismiss) private var dismiss
    let category: Category?
    let categories: [Category]?

    /// Muted palette for the donut, cycled by row order: deep green, gold,
    /// teal, ochre, slate, plum — matches the app's calm colour scheme
    /// instead of the default bright blue/green.
    private static let palette: [Color] = [
        Color(red: 0.07, green: 0.38, blue: 0.29),
        Color(red: 0.85, green: 0.64, blue: 0.25),
        Color(red: 0.24, green: 0.56, blue: 0.49),
        Color(red: 0.69, green: 0.49, blue: 0.17),
        Color(red: 0.36, green: 0.48, blue: 0.55),
        Color(red: 0.54, green: 0.43, blue: 0.48),
    ]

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
                        Text("\(EconomyLocale.kr(categories!.reduce(0) { $0 + abs($1.sum) })) kr")
                            .font(.title2.bold())
                    }
                    .position(x: frame.midX, y: frame.midY)
                }
            }
        }

        if let subcats = category?.subcategories.filter({ !$0.onParentalLeave && !$0.name.isEmpty && $0.value != 0 }),
           let sum = category?.sum, !subcats.isEmpty, sum != 0 {
            // Donut + custom legend: name, share and amount per row.
            // (No in-chart title — the navigation bar already shows it.)
            let names = subcats.map(\.name)
            let colors = names.indices.map { Self.palette[$0 % Self.palette.count] }
            VStack(spacing: 14) {
                Chart(subcats) { subcat in
                    SectorMark(
                        angle: .value(
                            Text(verbatim: subcat.name),
                            Double(abs(subcat.value)) / Double(abs(sum))
                        ),
                        innerRadius: .ratio(0.62),
                        angularInset: 2
                    )
                    .cornerRadius(4)
                    .foregroundStyle(by: .value(Text(verbatim: subcat.name), subcat.name))
                }
                .chartForegroundStyleScale(domain: names, range: colors)
                .chartLegend(.hidden)
                .frame(height: 190)
                .chartBackground { proxy in
                    GeometryReader { geo in
                        let frame = geo[proxy.plotFrame!]
                        VStack(spacing: 1) {
                            Text(EconomyLocale.isSwedish ? "Totalt" : "Total")
                                .font(.caption).foregroundStyle(.secondary)
                            Text("\(EconomyLocale.kr(sum)) kr")
                                .font(.title3.bold())
                        }
                        .position(x: frame.midX, y: frame.midY)
                    }
                }

                VStack(spacing: 0) {
                    ForEach(Array(zip(subcats, colors).enumerated()), id: \.offset) { offset, pair in
                        let (subcat, color) = pair
                        let share = Double(abs(subcat.value)) / Double(abs(sum))
                        HStack(spacing: 10) {
                            Circle().fill(color).frame(width: 10, height: 10)
                            Text(subcat.name).lineLimit(1)
                            Spacer(minLength: 12)
                            Text("\(Int((share * 100).rounded())) %")
                                .foregroundStyle(.secondary)
                            Text("\(EconomyLocale.kr(subcat.value)) kr")
                                .fontWeight(.semibold)
                                .frame(minWidth: 92, alignment: .trailing)
                        }
                        .padding(.vertical, 7)
                        if offset != subcats.count - 1 {
                            Divider()
                        }
                    }
                }
            }
        }

    }
}
#endif