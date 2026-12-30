#if canImport(SwiftUI)
import SwiftUI
#if canImport(AppKit)
import AppKit
#endif
import EconomyKit

// MARK: - Shared label style (ported from budget-app's CustomLabelStyle)

struct CustomLabelStyle: LabelStyle {
    @ScaledMetric private var iconWidth: Double = 40
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 0) {
            configuration.icon
                .imageScale(.large)
                .frame(width: iconWidth)
            configuration.title
        }
    }
}

// MARK: - Colors (ported from budget-app's ColorOption)

struct ColorOptions {
    static var all: [Color] = [
        .primary,
        .gray,
        .red,
        .orange,
        .yellow,
        .green,
        .mint,
        .cyan,
        .indigo,
        .purple,
    ]

    static var `default`: Color = .primary

    static func random() -> Color {
        if let element = ColorOptions.all.randomElement() {
            return element
        } else {
            return .primary
        }
    }
}

extension Color {
    var r: CGFloat { colorComponents.red }
    var g: CGFloat { colorComponents.green }
    var b: CGFloat { colorComponents.blue }
    var a: CGFloat { colorComponents.alpha }

    /// Platform bridge: SwiftUI Color has no public component accessor, so
    /// go through UIKit on iOS and AppKit on macOS (needed for `swift test`).
    private var colorComponents: (red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        #if canImport(UIKit)
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b, a)
        #elseif canImport(AppKit)
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? .white
        return (ns.redComponent, ns.greenComponent, ns.blueComponent, ns.alphaComponent)
        #else
        return (0, 0, 0, 1)
        #endif
    }

    var rgbaColor: RGBAColor {
        RGBAColor(r: self.r, g: self.g, b: self.b, a: self.a)
    }

    init(_ rgbaColor: RGBAColor) {
        self.init(red: rgbaColor.r, green: rgbaColor.g, blue: rgbaColor.b, opacity: rgbaColor.a)
    }
}

// MARK: - Current month card

/// Month-framed projection of the household budget: the same category sums
/// as the Balans section, presented as this month's expected income,
/// expenses and disposable leftover after savings, with a day-of-month
/// label. Projections only — the budget holds monthly estimates, not actuals.
/// The current-month projection card. Lives on the Hem (landing) tab;
/// Budget publishes the underlying totals to the shared store.
public struct CurrentMonthCard: View {
    public let balance: Balance
    public let progress: MonthProgress
    public let monthTitle: String

    public init(balance: Balance, progress: MonthProgress, monthTitle: String) {
        self.balance = balance
        self.progress = progress
        self.monthTitle = monthTitle
    }

    private var swedish: Bool { EconomyLocale.isSwedish }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(monthTitle).font(.headline)
                Spacer()
                Text(swedish ? "Dag \(progress.day) av \(progress.daysInMonth)" : "Day \(progress.day) of \(progress.daysInMonth)")
                    .font(.callout).foregroundStyle(.secondary)
            }
            VStack(spacing: 6) {
                monthRow(swedish ? "Förväntade inkomster" : "Expected income", value: balance.income, color: .green)
                monthRow(swedish ? "Förväntade utgifter" : "Expected expenses", value: balance.expenses, color: .red)
                Divider()
                monthRow(swedish ? "Beräknat överskott efter sparande" : "Projected leftover after savings", value: balance.afterSavings, color: balance.afterSavings < 0 ? .red : .primary, bold: true)
                    .accessibilityIdentifier("current-month-leftover")
            }
            if balance.savings > 0 {
                Text(swedish
                     ? "\(EconomyLocale.kr(balance.afterSavings)) kr kvar + \(EconomyLocale.kr(balance.savings)) kr sparande = \(EconomyLocale.kr(balance.absolute)) kr före sparande"
                     : "\(EconomyLocale.kr(balance.afterSavings)) kr left + \(EconomyLocale.kr(balance.savings)) kr savings = \(EconomyLocale.kr(balance.absolute)) kr before savings")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("current-month-balance-footnote")
            }
            Text(swedish
                 ? "Baserat på dina månatliga belopp — en prognos, inte faktiska transaktioner."
                 : "Based on your monthly amounts — a projection, not actual transactions.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private func monthRow(_ title: String, value: Int, color: Color, bold: Bool = false) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text("\(EconomyLocale.kr(value)) kr").foregroundColor(color).fontWeight(bold ? .bold : .regular)
        }
    }
}

// MARK: - Balance row (ported from budget-app's BalanceRow)

struct BalanceRow: View {

    @ScaledMetric var imageWidth: CGFloat = 40
    let balance: Balance
    var textColor: Color {
        if balance.afterSavings < 0 {
            return Color.red
        } else {
            return Color.primary
        }
    }

    private var headlineLabel: String {
        let sv = EconomyLocale.isSwedish
        let label = balance.afterSavings < 0
            ? (sv ? "Underskott" : "Deficit")
            : (sv ? "Överskott" : "Surplus")
        return balance.savings > 0
            ? label + (sv ? " efter sparande" : " after savings")
            : label
    }

    var body: some View {
        HStack {
            Label {
                VStack(alignment: .leading, spacing: 15) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(EconomyLocale.kr(balance.afterSavings)) kr")
                            .fontWeight(.bold)
                            .foregroundStyle(textColor)
                            .accessibilityIdentifier("budget-balance-amount")
                        Text(headlineLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    BalanceMeter(balance: balance)
                        .padding(.vertical, 3)
                    if balance.savings > 0 {
                        Text(EconomyLocale.isSwedish
                             ? "\(EconomyLocale.kr(balance.afterSavings)) kr kvar + \(EconomyLocale.kr(balance.savings)) kr sparande = \(EconomyLocale.kr(balance.absolute)) kr före sparande"
                             : "\(EconomyLocale.kr(balance.afterSavings)) kr left + \(EconomyLocale.kr(balance.savings)) kr savings = \(EconomyLocale.kr(balance.absolute)) kr before savings")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("budget-balance-footnote")
                    }
                }
            } icon: {
                Image(systemName: "scalemass.fill")
                    .foregroundStyle(Color.accentColor)
                    .padding(.trailing, 15)
            }
            .labelStyle(CustomLabelStyle())
        }
    }
}

// MARK: - Balance meter: green buffer (leftover after savings) is leftmost,
// blue savings is next, and the grey track is the rest of the income.
// A missing segment has zero width.
struct BalanceMeter: View {
    let balance: Balance

    private var savingsFraction: Double {
        guard balance.income > 0 else { return 0 }
        return min(max(Double(balance.savings) / Double(balance.income), 0), 1)
    }

    private var bufferFraction: Double {
        guard balance.income > 0 else { return 0 }
        let room = 1 - savingsFraction
        return min(max(Double(balance.afterSavings) / Double(balance.income), 0), room)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.gray.opacity(0.2))
                if bufferFraction > 0 {
                    Rectangle().fill(.green)
                        .frame(width: geo.size.width * bufferFraction)
                }
                if savingsFraction > 0 {
                    Rectangle().fill(.blue)
                        .frame(width: geo.size.width * savingsFraction)
                        .offset(x: geo.size.width * bufferFraction)
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: 8)
        .accessibilityHidden(true) // the savings/after-savings text below states it
    }
}

// MARK: - Category row (ported from budget-app's CategoryRow)

struct CategoryRow: View {

    @ScaledMetric var imageWidth: CGFloat = 40

    let category: Category

    var body: some View {
        HStack {
            Label {
                VStack(alignment: .leading, spacing: 5) {
                    Text(category.title)
                        .fontWeight(.bold)

                    if let source = category.source {
                        // Linked row: name the source instead of listing subcategories.
                        Text(source.sourceLabel)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        // Join subcategory names, skipping blanks: a snapshot
                        // row with no person (e.g. plain "Nettolön") has an
                        // empty subcategory name and shows no subheading
                        // instead of a duplicated or blank line.
                        let activeNames = category.subcategories
                            .filter { !$0.isPaused && !$0.name.isEmpty }
                            .map(\.name)
                        if !activeNames.isEmpty {
                            Text(activeNames.joined(separator: ", "))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        // Paused rows: still listed, but marked so the
                        // missing amount is not a surprise.
                        let leaveNames = category.subcategories
                            .filter { $0.onParentalLeave && !$0.name.isEmpty }
                            .map(\.name)
                        if !leaveNames.isEmpty {
                            Text(EconomyLocale.isSwedish
                                 ? "\(leaveNames.joined(separator: ", ")) — föräldrapenning"
                                 : "\(leaveNames.joined(separator: ", ")) — on parental leave")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .italic()
                        }
                        let manualPausedNames = category.subcategories
                            .filter { $0.paused && !$0.onParentalLeave && !$0.name.isEmpty }
                            .map(\.name)
                        if !manualPausedNames.isEmpty {
                            Text(EconomyLocale.isSwedish
                                 ? "\(manualPausedNames.joined(separator: ", ")) — pausad"
                                 : "\(manualPausedNames.joined(separator: ", ")) — paused")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .italic()
                        }
                    }
                }
            } icon: {
                Image(systemName: category.symbol)
                    .foregroundStyle(Color(category.color))
                    .padding(.trailing, 15)
            }
            .labelStyle(CustomLabelStyle())

        }
        .badge(category.sum)
    }
}

// MARK: - Subcategory row (ported from budget-app's SubcategoryRow)

struct SubcategoryRow: View {
    @Binding var subcategory: Subcategory
    var focusedSub: FocusState<Subcategory?>.Binding
    var onDuplicate: (() -> Void)? = nil
    /// Other categories this row may move to, including categories of a
    /// different type. Empty when the row is not movable (e.g. a new category).
    var moveTargets: [Category] = []
    var onMoveTo: ((Category) -> Void)? = nil

    /// Linked rows follow the shared store and paused salary rows keep their
    /// stored amount: neither is hand-editable here (the value would be
    /// overwritten by the next sync), so they render read-only instead.
    private var isReadOnly: Bool { subcategory.source != nil || subcategory.isPaused }

    var body: some View {
        Group {
        if isReadOnly {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(subcategory.name.isEmpty ? "—" : subcategory.name)
                        .fontWeight(.medium)
                        .foregroundStyle(subcategory.isPaused ? .secondary : .primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if subcategory.onParentalLeave {
                    InfoButton(
                        title: EconomyLocale.isSwedish ? "Pausad lön" : "Paused salary",
                        text: EconomyLocale.isSwedish
                            ? "Den här personen har föräldrapenning kopplad i budgeten, så lönen räknas inte in just nu. Ta bort föräldrapenningen för att slå på lönen igen."
                            : "This person has parental leave linked in the budget, so their salary is not counted right now. Remove the parental leave link to turn the salary back on.")
                }
                Text("\(EconomyLocale.kr(subcategory.value)) kr")
                    .fontWeight(.bold)
                    .foregroundStyle(subcategory.isPaused ? .secondary : .primary)
                rowMenuButton
            }
            .padding(.vertical, 4)
        } else {
            HStack(spacing: 12) {
                TextField(EconomyLocale.isSwedish ? "Beskrivning" : "Description", text: $subcategory.name)
                    .focused(focusedSub, equals: subcategory)
                Divider()
                TextField("kr", value: $subcategory.value, formatter: EconomyLocale.krFormatter)
                    .focused(focusedSub, equals: subcategory)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.trailing)
                    #if canImport(UIKit)
                    .keyboardType(.numberPad)
                    #endif
                    .frame(width: 84)
                // Suffix label: "kr" as the field placeholder only shows
                // when empty, so a filled field needs the unit beside it.
                Text("kr")
                    .foregroundStyle(.secondary)
                rowMenuButton
            }
            .padding(.vertical, 4)
        }
        }
        // One menu for both branches: it used to live only on the
        // read-only branch, so a normal editable row could never
        // be paused in the first place. The visible \u2026 button uses
        // the same content, since long-pressing a row is fiddly.
        .contextMenu { rowMenuItems }
    }

    /// Visible \u2026 button opening the same menu as the long-press.
    private var rowMenuButton: some View {
        Menu {
            rowMenuItems
        } label: {
            Image(systemName: "ellipsis")
                .padding(.horizontal, 6)
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(EconomyLocale.isSwedish ? "Radmeny" : "Row menu")
    }

    @ViewBuilder
    private var rowMenuItems: some View {
        if subcategory.source != nil {
            Button(action: { subcategory.source = nil }) {
                Label(EconomyLocale.isSwedish ? "Koppla från" : "Unlink", systemImage: "link.badge.minus")
            }
        }
        if subcategory.source == nil {
            if subcategory.paused {
                Button(action: { subcategory.paused = false }) {
                    Label(EconomyLocale.isSwedish ? "Återuppta rad" : "Resume row", systemImage: "play")
                }
            } else if !subcategory.onParentalLeave {
                Button(action: { subcategory.paused = true }) {
                    Label(EconomyLocale.isSwedish ? "Pausa rad" : "Pause row", systemImage: "pause")
                }
                if let onDuplicate {
                    Button(action: onDuplicate) {
                        Label(EconomyLocale.isSwedish ? "Duplicera" : "Duplicate", systemImage: "plus")
                    }
                }
            }
            if let onMoveTo, !moveTargets.isEmpty {
                Menu {
                    ForEach(moveTargets) { target in
                        Button(action: { onMoveTo(target) }) {
                            Text(target.title.isEmpty ? "—" : target.title)
                        }
                    }
                } label: {
                    Label(EconomyLocale.isSwedish ? "Flytta till…" : "Move to…", systemImage: "arrow.right.circle")
                }
            }
        }
    }

    private var subtitle: String {
        if subcategory.onParentalLeave {
            return EconomyLocale.isSwedish ? "Pausad — föräldrapenning" : "Paused — parental leave"
        }
        if subcategory.paused {
            return EconomyLocale.isSwedish ? "Pausad — räknas inte med" : "Paused — not counted"
        }
        if let source = subcategory.source {
            return source.sourceLabel
        }
        return EconomyLocale.isSwedish ? "Manuell rad" : "Manual row"
    }
}

// MARK: - Category editor (ported from budget-app's CategoryEditor)

struct CategoryEditor: View {
    @Binding var category: Category
    var onDeleteCategory: (() -> Void)? = nil
    /// Other categories, across all types, a row here may be moved to.
    var moveTargets: [Category] = []
    var onMoveRow: ((Subcategory, Category) -> Void)? = nil

    @FocusState var focusedSubcategory: Subcategory?
    @State private var isPickingSymbol = false
    @State private var confirmDeleteCategory = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    Button {
                        isPickingSymbol.toggle()
                    } label: {
                        Image(systemName: category.symbol)
                            .imageScale(.large)
                            .foregroundColor(Color(category.color))
                            .padding(8)
                            .background(Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(EconomyLocale.isSwedish ? "Byt ikon" : "Change icon")

                    TextField(EconomyLocale.isSwedish ? "Ny kategori" : "New category", text: $category.title)
                        .font(.title2.weight(.semibold))
                    Spacer()
                    Text("\(EconomyLocale.kr(category.sum)) kr")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            } header: {
                Text(EconomyLocale.isSwedish ? "Kategori" : "Category")
            }

            Section(EconomyLocale.isSwedish ? "Typ" : "Type") {
                Picker(EconomyLocale.isSwedish ? "Typ" : "Type", selection: $category.categoryType) {
                    ForEach(CategoryType.allCases) { value in
                        Text(value.displayName).tag(value)
                    }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            }

            Section {
                ForEach(category.subcategories.indices, id: \.self) { index in
                    SubcategoryRow(subcategory: $category.subcategories[index], focusedSub: $focusedSubcategory, onDuplicate: {
                        category.subcategories.insert(duplicating(category.subcategories[index]), at: index + 1)
                    }, moveTargets: moveTargets, onMoveTo: { target in
                        if let onMoveRow {
                            onMoveRow(category.subcategories[index], target)
                        }
                    })
                }
                .onDelete(perform: { indexSet in
                    category.subcategories.remove(atOffsets: indexSet)
                })
                .onMove(perform: { indexSet, destination in
                    category.subcategories.move(fromOffsets: indexSet, toOffset: destination)
                })

                Button {
                    let newSubcat = Subcategory(name: "", value: 0)
                    category.subcategories.append(newSubcat)
                    focusedSubcategory = newSubcat
                } label: {
                    Label(category.categoryType == .expense
                          ? (EconomyLocale.isSwedish ? "Ny utgift" : "New expense")
                          : (EconomyLocale.isSwedish ? "Ny inkomst" : "New income"),
                          systemImage: "plus")
                }
                .buttonStyle(.borderless)
            } header: {
                Text(category.categoryType == .expense
                     ? (EconomyLocale.isSwedish ? "Utgifter" : "Expenses")
                     : (EconomyLocale.isSwedish ? "Inkomster" : "Income"))
            } footer: {
                Text(EconomyLocale.isSwedish
                     ? "Länkade rader uppdateras automatiskt från Lön, föräldrapenning eller Lån. En person med föräldrapenning pausar sin lön här tills länken tas bort."
                     : "Linked rows update automatically from Salary, Parental Leave, or Loans. A person with parental leave pauses their salary here until the link is removed.")
            }

            if category.sum != 0 && !category.subcategories.isEmpty {
                Section(EconomyLocale.isSwedish ? "Fördelning" : "Breakdown") {
                    BalanceView(category: category, categories: nil)
                        .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                }
            }

            if onDeleteCategory != nil {
                Section {
                    Button(role: .destructive) {
                        confirmDeleteCategory = true
                    } label: {
                        Text(EconomyLocale.isSwedish ? "Ta bort kategori" : "Delete category")
                    }
                }
                .confirmationDialog(EconomyLocale.isSwedish ? "Ta bort kategorin?" : "Delete category?", isPresented: $confirmDeleteCategory) {
                    Button(EconomyLocale.isSwedish ? "Ta bort" : "Delete", role: .destructive) { onDeleteCategory?() }
                    Button(EconomyLocale.isSwedish ? "Avbryt" : "Cancel", role: .cancel) {}
                } message: {
                    Text(EconomyLocale.isSwedish ? "Kategorin och dess rader tas bort. Länkade rader kan läggas till igen." : "The category and its rows are removed. Linked rows can be added again.")
                }
            }
        }
        .navigationTitle(category.title.isEmpty
                        ? (EconomyLocale.isSwedish ? "Ny kategori" : "New category")
                        : category.title)
#if os(iOS)
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
#endif
        .sheet(isPresented: $isPickingSymbol) {
            SymbolPicker(category: $category)
        }
    }
}

// MARK: - Symbol picker (ported from budget-app's SymbolPicker)

struct SymbolPicker: View {
    @Binding var category: Category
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
                Image(systemName: category.symbol)
                    .font(.title)
                    .imageScale(.large)
                    .foregroundColor(selectedColor)

            }
            .padding()

            HStack {
                ForEach(ColorOptions.all, id: \.self) { color in
                    Button {
                        selectedColor = color
                        category.color = color.rgbaColor
                    } label: {
                        Circle()
                            .foregroundColor(color)
                    }
                }
            }
            .padding(.horizontal)
            .frame(height: 40)

            Divider()

            SymbolCatalogView(symbol: $category.symbol, tint: selectedColor)
        }
        .onAppear {
            selectedColor = Color(category.color)
        }
    }
}
#endif