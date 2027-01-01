#if canImport(SwiftUI)
import Charts
import SwiftUI
import EconomyKit

/// Donut charts for the budget. The all-categories view is a working
/// breakdown, not decoration: it states the total against income, lists
/// every slice with share and amount, and taps through to the category.
/// The single-category variant is embedded in the category editor.
struct BalanceView: View {
    @StateObject private var economy = EconomyStoreModel()

    let category: Category?
    let categories: [Category]?
    let balance: Balance?
    let onSelectCategory: ((Category) -> Void)?

    init(category: Category?,
         categories: [Category]?,
         balance: Balance? = nil,
         onSelectCategory: ((Category) -> Void)? = nil) {
        self.category = category
        self.categories = categories
        self.balance = balance
        self.onSelectCategory = onSelectCategory
    }

    private var swedish: Bool { EconomyLocale.isSwedish }
    private var roundedAmounts: Bool { economy.values.roundHomeAmounts }

    var body: some View {
        if let category {
            singleCategoryView(category)
        } else {
            allCategoriesView
        }
    }

    // MARK: - All categories

    private struct Slice: Identifiable {
        let id: String          // display title, used as the chart key
        let title: String
        let amount: Int         // absolute value
        let color: Color
        let category: Category? // nil for the grouped "Other" slice
    }

    private var expenseCategories: [Category] {
        (categories ?? [])
            .filter { $0.categoryType == .expense && $0.sum != 0 }
            .sorted { abs($0.sum) > abs($1.sum) }
    }

    private var totalExpenses: Int {
        expenseCategories.reduce(0) { $0 + abs($1.sum) }
    }

    /// Slices sorted biggest first. With more than four categories,
    /// slices under 3% are grouped into one "Other" slice so the ring
    /// stays readable and the legend stays short.
    private var slices: [Slice] {
        let cats = expenseCategories
        guard totalExpenses > 0 else { return [] }
        var main: [Slice] = []
        var otherAmount = 0
        for (index, cat) in cats.enumerated() {
            let amount = abs(cat.sum)
            if cats.count > 4 && Double(amount) / Double(totalExpenses) < 0.03 {
                otherAmount += amount
            } else {
                main.append(Slice(id: cat.title, title: cat.title,
                                  amount: amount,
                                  color: visibleColor(for: cat, index: index),
                                  category: cat))
            }
        }
        if otherAmount > 0 {
            main.append(Slice(id: swedish ? "Övrigt" : "Other",
                              title: swedish ? "Övrigt" : "Other",
                              amount: otherAmount, color: .gray, category: nil))
        }
        return main
    }

    private static let slicePalette: [Color] = [.blue, .green, .orange, .purple, .pink, .teal, .red, .indigo]

    /// Stored colours can be invisible (legacy white, fully transparent)
    /// and vanish from the ring and legend. Fall back to a palette colour
    /// by position so every slice stays readable.
    private func visibleColor(for cat: Category, index: Int) -> Color {
        let c = cat.color
        if c.a < 0.1 || (c.r >= 0.95 && c.g >= 0.95 && c.b >= 0.95) {
            return Self.slicePalette[index % Self.slicePalette.count]
        }
        return Color(c)
    }

    private var allCategoriesView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Keep the overview, chart, and category list as separate
                // visual groups instead of one dense stack of text and dividers.
                sectionCard(VStack(alignment: .leading, spacing: 12) {
                    Text(contextLine)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let insight {
                        Divider().foregroundStyle(.secondary.opacity(0.2))
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "lightbulb").foregroundStyle(.secondary)
                            Text(insight)
                        }
                        .font(.callout)
                    }
                })

                if slices.isEmpty {
                    Text(swedish ? "Inga utgifter ännu." : "No expenses yet.")
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 16)
                } else {
                    sectionHeading(swedish ? "Fördelning" : "Breakdown")
                    sectionCard(VStack(spacing: 16) {
                        Chart(slices) { slice in
                            SectorMark(
                                angle: .value("Amount", slice.amount),
                                innerRadius: .ratio(0.62)
                            )
                            .foregroundStyle(by: .value("Category", slice.title))
                        }
                        .chartForegroundStyleScale(domain: slices.map(\.title),
                                                   range: slices.map(\.color))
                        .chartLegend(.hidden)
                        .chartXAxis(.hidden)
                        .chartYAxis(.hidden)
                        .frame(height: 240)
                        .overlay {
                            VStack(spacing: 2) {
                                Text("\(EconomyLocale.budgetKr(totalExpenses, rounded: roundedAmounts)) kr")
                                    .font(.title2).bold()
                                Text(swedish ? "per månad" : "per month")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        fixedFlexibleStrip
                    })

                    sectionHeading(swedish ? "Kategorier" : "Categories")
                    sectionCard(breakdownList)
                }

                if pausedTotal > 0 {
                    Text(swedish
                         ? "Pausade rader räknas inte in: \(EconomyLocale.budgetKr(pausedTotal)) kr"
                         : "Paused rows are not counted: \(EconomyLocale.budgetKr(pausedTotal)) kr")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 16)
                }
            }
            .padding(.vertical, 8)
        }
        .navigationTitle(swedish ? "Utgifter" : "Expenses")
        #if canImport(UIKit)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fontWeight(.bold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 4)
    }

    private func sectionCard<Content: View>(_ content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
    }

    private var contextLine: String {
        guard let balance, balance.income > 0 else {
            return "\(EconomyLocale.budgetKr(totalExpenses)) kr \(swedish ? "per månad · planerade utgifter" : "per month · planned expenses")"
        }
        let spent = "\(EconomyLocale.budgetKr(-balance.expenses)) kr \(swedish ? "av" : "of") \(EconomyLocale.budgetKr(balance.income)) kr \(swedish ? "inkomst" : "income")"
        if balance.absolute >= 0 {
            return "\(spent) · \(EconomyLocale.budgetKr(balance.absolute)) kr \(swedish ? "kvar" : "left")"
        }
        return "\(spent) · \(EconomyLocale.budgetKr(-balance.absolute)) kr \(swedish ? "underskott" : "deficit")"
    }

    /// One restrained, data-driven tip. Priority: deficit, thin
    /// margin, dominance, fixed share, flexible room. Never more
    /// than one — this view informs, it does not nag.
    private var insight: String? {
        if let balance, balance.income > 0 {
            if balance.absolute < 0 {
                return swedish
                    ? "Utgifterna är \(EconomyLocale.budgetKr(-balance.absolute)) kr högre än inkomsten — börja med de flexibla raderna."
                    : "Expenses are \(EconomyLocale.budgetKr(-balance.absolute)) kr above income — start with the flexible rows."
            }
            if Double(balance.absolute) / Double(balance.income) < 0.10 {
                return swedish
                    ? "Marginalen är liten: \(EconomyLocale.budgetKr(balance.absolute)) kr kvar av \(EconomyLocale.budgetKr(balance.income)) kr inkomst. Sikta på en buffert för oväntade utgifter."
                    : "The margin is thin: \(EconomyLocale.budgetKr(balance.absolute)) kr left of \(EconomyLocale.budgetKr(balance.income)) kr income. Aim to keep a buffer for unexpected expenses."
            }
        }
        if let largest = slices.first, totalExpenses > 0,
           Double(largest.amount) / Double(totalExpenses) >= 0.5 {
            return swedish
                ? "\(largest.title) tar \(percent(largest.amount, of: totalExpenses))% av utgifterna — den största posten."
                : "\(largest.title) takes \(percent(largest.amount, of: totalExpenses))% of expenses — the largest item."
        }
        if fixedAmount > 0, totalExpenses > 0,
           Double(fixedAmount) / Double(totalExpenses) >= 0.6 {
            return swedish
                ? "\(percent(fixedAmount, of: totalExpenses))% är fast (lån) — resten är det du kan ändra."
                : "\(percent(fixedAmount, of: totalExpenses))% is fixed (loans) — the rest is what you can change."
        }
        if totalExpenses > 0 && fixedAmount < totalExpenses {
            return swedish
                ? "\(EconomyLocale.budgetKr(totalExpenses - fixedAmount)) kr är flexibelt — där finns utrymme om du behöver justera."
                : "\(EconomyLocale.budgetKr(totalExpenses - fixedAmount)) kr is flexible — room to adjust if you need to."
        }
        return nil
    }

    /// Amount of counted, non-paused expense rows linked to a loan —
    /// the part of the budget that cannot be changed month to month.
    private var fixedAmount: Int {
        (categories ?? [])
            .filter { $0.categoryType == .expense }
            .flatMap(\.subcategories)
            .filter { !$0.isPaused && $0.source == .loan }
            .reduce(0) { $0 + abs($1.value) }
    }

    private var pausedTotal: Int {
        (categories ?? [])
            .filter { $0.categoryType == .expense }
            .flatMap(\.subcategories)
            .filter { $0.isPaused && $0.value != 0 }
            .reduce(0) { $0 + abs($1.value) }
    }

    @ViewBuilder
    private var fixedFlexibleStrip: some View {
        if fixedAmount > 0 && totalExpenses > 0 {
            let flexible = totalExpenses - fixedAmount
            VStack(alignment: .leading, spacing: 10) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 5)
                            .fill(Color.secondary.opacity(0.2))
                        RoundedRectangle(cornerRadius: 5)
                            .fill(.primary)
                            .frame(width: geo.size.width * Double(fixedAmount) / Double(totalExpenses))
                    }
                }
                .frame(height: 10)

                HStack {
                    Text("\(swedish ? "Fast (lån)" : "Fixed (loans)") \(EconomyLocale.budgetKr(fixedAmount)) kr · \(percent(fixedAmount, of: totalExpenses))%")
                    Spacer()
                    Text("\(swedish ? "Flexibelt" : "Flexible") \(EconomyLocale.budgetKr(flexible)) kr")
                        .foregroundStyle(.secondary)
                }
                .font(.footnote)

                Text(swedish
                     ? "Fast = lånebetalningar. Flexibelt = allt annat — inte alltid lika lätt att ändra."
                     : "Fixed = loan payments. Flexible = everything else — not always easy to change.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var breakdownList: some View {
        VStack(spacing: 10) {
            ForEach(slices) { slice in
                if let onSelectCategory, let category = slice.category {
                    Button {
                        onSelectCategory(category)
                    } label: {
                        breakdownRow(slice)
                    }
                    .buttonStyle(.plain)
                } else {
                    breakdownRow(slice)
                }
            }
        }
    }

    private func breakdownRow(_ slice: Slice) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(slice.color)
                .frame(width: 12, height: 12)
            Text(slice.title)
            Spacer()
            Text("\(percent(slice.amount, of: totalExpenses))%")
                .foregroundStyle(.secondary)
            Text("\(EconomyLocale.budgetKr(slice.amount)) kr")
                .fontWeight(.semibold)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    private func percent(_ amount: Int, of total: Int) -> Int {
        guard total != 0 else { return 0 }
        return Int((Double(amount) / Double(total) * 100).rounded())
    }

    // MARK: - Single category (embedded in the category editor)

    private func singleCategoryView(_ category: Category) -> some View {
        // Paused rows are excluded here too, matching Category.sum and
        // the all-categories donut — they stay stored, just not counted.
        let subcats = category.subcategories
            .filter { !$0.isPaused && $0.value != 0 }
            .sorted { abs($0.value) > abs($1.value) }
        let paused = category.subcategories
            .filter { $0.isPaused && $0.value != 0 }
            .reduce(0) { $0 + abs($1.value) }
        let total = subcats.reduce(0) { $0 + abs($1.value) }
        let colors = BreakdownColorPalette.colors(count: subcats.count)

        return VStack(spacing: 14) {
            Chart(subcats) { subcat in
                SectorMark(
                    angle: .value("Amount", abs(subcat.value)),
                    innerRadius: .ratio(0.62)
                )
                .foregroundStyle(by: .value("Name", subcat.name))
            }
            .chartForegroundStyleScale(
                domain: subcats.map(\.name),
                range: subcats.indices.map { index in
                    Color(colors[index])
                }
            )
            .chartLegend(.hidden)
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 220)
            .overlay {
                Text("\(EconomyLocale.budgetKr(total, rounded: roundedAmounts)) kr")
                    .font(.title2).bold()
            }

            VStack(spacing: 0) {
                ForEach(Array(subcats.enumerated()), id: \.element.id) { index, subcat in
                    HStack {
                        Circle()
                            .fill(Color(colors[index]))
                            .frame(width: 10, height: 10)
                        Text(subcat.name)
                        Spacer()
                        Text("\(percent(abs(subcat.value), of: total))%")
                            .foregroundStyle(.secondary)
                        Text("\(EconomyLocale.budgetKr(abs(subcat.value))) kr")
                    }
                    .padding(.vertical, 6)
                    if index < subcats.count - 1 {
                        Divider()
                    }
                }
            }

            if paused > 0 {
                Text(swedish
                     ? "Pausade rader räknas inte in: \(EconomyLocale.budgetKr(paused)) kr"
                     : "Paused rows are not counted: \(EconomyLocale.budgetKr(paused)) kr")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
#endif
