#if canImport(SwiftUI)
import SwiftUI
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
    var r: CGFloat { UIColor(self).colorComponents.red }
    var g: CGFloat { UIColor(self).colorComponents.green }
    var b: CGFloat { UIColor(self).colorComponents.blue }
    var a: CGFloat { UIColor(self).colorComponents.alpha }

    var rgbaColor: RGBAColor {
        RGBAColor(r: self.r, g: self.g, b: self.b, a: self.a)
    }

    init(_ rgbaColor: RGBAColor) {
        self.init(red: rgbaColor.r, green: rgbaColor.g, blue: rgbaColor.b, opacity: rgbaColor.a)
    }
}

extension UIColor {
    var colorComponents: (red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)

        return (r, g, b, a)
    }
}

// MARK: - Balance row (ported from budget-app's BalanceRow)

struct BalanceRow: View {

    @ScaledMetric var imageWidth: CGFloat = 40
    let balance: Balance
    /// Sign only: red means a deficit (expenses exceed income). Any
    /// positive balance is green — a low leftover share is still a surplus,
    /// not a warning.
    var meterColor: Color {
        balance.absolute < 0 ? .red : .green
    }
    var textColor: Color {
        if balance.absolute < 0 {
            return Color.red
        } else {
            return Color.primary
        }
    }

    var body: some View {
        HStack {
            Label {
                VStack(alignment: .leading, spacing: 15) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(balance.absolute) kr")
                            .fontWeight(.bold)
                            .foregroundStyle(textColor)
                        Text(balance.absolute < 0 ? "Underskott" : "Överskott")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(
                        value: Double(balance.absolute),
                        total: Double(balance.income)).padding(.vertical, 3)
                    .progressViewStyle(.linear)
                    .tint(meterColor)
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
                        let subheading = category.subcategories.map(\.name)
                            .filter { !$0.isEmpty }.joined(separator: ", ")
                        if !subheading.isEmpty {
                            Text(subheading)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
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
    var body: some View {
        HStack {
            TextField("Beskrivning", text: $subcategory.name)
                .focused(focusedSub, equals: subcategory)
            Divider()
            TextField("kr", value: $subcategory.value, formatter: NumberFormatter())
                .focused(focusedSub, equals: subcategory)
                .fontWeight(.bold)
                .multilineTextAlignment(.trailing)
                .keyboardType(.numberPad)
        }
    }
}

// MARK: - Category editor (ported from budget-app's CategoryEditor)

struct CategoryEditor: View {
    @Binding var category: Category

    @Environment(\.dismiss) private var dismiss
    @FocusState var focusedSubcategory: Subcategory?
    @State private var isPickingSymbol = false

    var body: some View {
        List {
            HStack {
                Button {
                    isPickingSymbol.toggle()
                } label: {
                    Image(systemName: category.symbol)
                        .imageScale(.large)
                        .foregroundColor(Color(category.color))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 5)
                .padding(.vertical, 10)

                TextField("Ny kategori", text: $category.title)
                    .font(.title2)
                Spacer()
                Text("\(category.sum) kr").fontWeight(.bold)
            }
            .padding(.top, 5)
            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }

            HStack {
                Picker("Expense", selection: $category.categoryType) {
                    ForEach(CategoryType.allCases) { value in
                        Text(value.name)
                            .tag(value)
                    }
                }
                .pickerStyle(.segmented)

            }

            ForEach($category.subcategories) { $item in
                SubcategoryRow(subcategory: $item, focusedSub: $focusedSubcategory)
            }
            .onDelete(perform: { indexSet in
                category.subcategories.remove(atOffsets: indexSet)
            })

            Button {
                let newSubcat = Subcategory(name: "", value: 0)
                category.subcategories.append(newSubcat)
                focusedSubcategory = newSubcat
            } label: {
                HStack {
                    Image(systemName: "plus")
                    Text(category.categoryType == .expense ? "Ny utgift" : "Ny inkomst")
                }
            }
            .buttonStyle(.borderless)

            if (category.sum != 0) {
                Section(content: {
                    BalanceView(category: category, categories: nil)
                })
            }
        }.listRowSeparator(.hidden, edges: .all)

#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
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
    @State private var symbolNames = CategorySymbols.symbolNames
    @State private var searchInput = ""

    var columns = Array(repeating: GridItem(.flexible()), count: 6)

    var body: some View {
        VStack {
            HStack {
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("Klar")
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

            ScrollView {
                LazyVGrid(columns: columns) {
                    ForEach(symbolNames, id: \.self) { symbolItem in
                        Button {
                            category.symbol = symbolItem
                        } label: {
                            Image(systemName: symbolItem)
                                .imageScale(.large)
                                .foregroundColor(selectedColor)
                                .padding(5)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .drawingGroup()
            }
        }
        .onAppear {
            selectedColor = Color(category.color)
        }
    }
}
#endif