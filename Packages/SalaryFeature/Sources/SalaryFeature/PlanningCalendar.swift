#if canImport(SwiftUI)
import SwiftUI
import EconomyKit

struct PlanningCalendar: View {
    private let calendar = Calendar(identifier: .iso8601)

    /// Helt dagsbelopp (100 %) från senaste beräkningen (nil = inte beräknad)
    var dagslön: Int? = nil
    /// The plan belongs to one household member. Each member gets their own
    /// stored plan; `nil` (previews, no member picked) uses the legacy key.
    var memberID: UUID? = nil
    /// Called after every plan write so the parent can re-read the plan
    /// (basis text, monthly breakdown). Without this the parent only
    /// re-renders on incidental state changes and its view goes stale.
    var onPlanChanged: (() -> Void)? = nil

    private var plannedDaysKey: String {
        memberID.map { "plannedDays.\($0.uuidString)" } ?? "plannedDays"
    }

    private var plannedDays: String {
        if let memberID {
            let key = "plannedDays.\(memberID.uuidString)"
            if let value = UserDefaults.standard.string(forKey: key) { return value }
            // One-time migration: the pre-person plan belongs to the
            // first member who opens the calendar.
            let legacy = UserDefaults.standard.string(forKey: "plannedDays") ?? ""
            if !legacy.isEmpty {
                UserDefaults.standard.set(legacy, forKey: key)
                UserDefaults.standard.removeObject(forKey: "plannedDays")
            }
            return legacy
        }
        return UserDefaults.standard.string(forKey: "plannedDays") ?? ""
    }

    /// Non-mutating writer (a computed-property setter would require
    /// `mutating` at every call site in this struct). Bumping
    /// `planRevision` forces the grid to redraw from storage after a tap,
    /// instead of relying on an incidental parent re-render.
    private func setPlannedDays(_ value: String) {
        UserDefaults.standard.set(value, forKey: plannedDaysKey)
        planRevision += 1
        onPlanChanged?()
    }

    @State private var selectedDate: Date = Date()
    @State private var weekdayPattern: Set<Int> = [] // kalender-veckodagar: 1=sön ... 7=lör
    @State private var blockedTaps = 0 // ökar när budgeten stoppar ett tryck (haptisk feedback)
    @State private var planRevision = 0
    @State private var showClearConfirmation = false
    /// Visas efter "Fyll månad" när budgeten tog slut innan alla dagar i mönstret rymdes.
    @State private var fillNotice: String? = nil

    
    private let budget = 195
    
    var body: some View {
        let byDate = planByDate
        VStack(spacing: 16) {
            calendarHeader
            monthStrip
            HStack {
                Spacer()
                copyMonthMenu
            }
            // Passing planRevision here makes plan writes re-render the grid.
            calendarGrid(for: displayedMonth, byDate: byDate, revision: planRevision)
            quickFill
            if let fillNotice {
                Text(fillNotice)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .accessibilityIdentifier("calendar-fill-notice")
            }
            summary(byDate: byDate)
            legend
        }
        .sensoryFeedback(.error, trigger: blockedTaps)
    }
    
    // MARK: - Header
    
    private var calendarHeader: some View {
        HStack {
            Text(monthYearString)
                .font(.title3)
                .bold()

            Spacer()

            Button(action: { withAnimation { selectedDate = Date() } }) {
                Text(EconomyLocale.isSwedish ? "Idag" : "Today")
                    .font(.footnote)
                    .bold()
            }
            .buttonStyle(.bordered)
            .disabled(calendar.isDate(displayedMonth, equalTo: Date(), toGranularity: .month))
            .accessibilityIdentifier("calendar-today")
            .padding(.trailing, 4)


            
            Button(action: {
                if let newDate = calendar.date(byAdding: .month, value: -1, to: selectedDate) {
                    withAnimation { selectedDate = newDate }
                }
            }) {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .padding(8)
            }

            Button(action: {
                if let newDate = calendar.date(byAdding: .month, value: 1, to: selectedDate) {
                    withAnimation { selectedDate = newDate }
                }
            }) {
                Image(systemName: "chevron.right")
                    .font(.headline)
                    .padding(8)
            }
        }
    }
    
    /// Tiny tappable month strip under the header: the previous month,
    /// the current one, and the next two. It follows the displayed month.
    private var monthStrip: some View {
        HStack(spacing: 8) {
            ForEach([-1, 0, 1, 2], id: \.self) { offset in
                if let date = calendar.date(byAdding: .month, value: offset, to: displayedMonth) {
                    let isCurrent = offset == 0
                    Button(action: {
                        withAnimation { selectedDate = date }
                    }) {
                        Text(monthChipLabel(for: date))
                            .font(.caption)
                            .bold()
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 14)
                                .fill(isCurrent ? Color.accentColor : Color(.systemGray5)))
                            .foregroundStyle(isCurrent ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func monthChipLabel(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        formatter.locale = Locale.autoupdatingCurrent
        let name = formatter.string(from: date).capitalized
        // Disambiguate when the strip crosses a year boundary.
        return calendar.component(.year, from: date) == calendar.component(.year, from: displayedMonth)
            ? name
            : "\(name) '\(String(calendar.component(.year, from: date)).suffix(2))"
    }

    // MARK: - Grid

    private func calendarGrid(for month: Date, byDate: [Date: Int], revision: Int) -> some View {
        _ = revision
        let weeks = calendarWeeks(for: month)
        let grid = VStack(spacing: 6) {
            // Weekday headers
            HStack(spacing: 6) {
                // Index som ID – tecknen har dubletter (T och S) och får ej användas som ID
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption)
                        .bold()
                        .frame(maxWidth: .infinity)
                }
            }

            // Days – en rad per vecka
            ForEach(weeks.indices, id: \.self) { weekIndex in
                HStack(spacing: 6) {
                    ForEach(weeks[weekIndex].indices, id: \.self) { dayIndex in
                        dayCell(for: weeks[weekIndex][dayIndex], month: month, byDate: byDate)
                    }
                }
            }
        }
        return grid
    }
    
    private func dayCell(for day: Int?, month: Date, byDate: [Date: Int]) -> some View {
        Group {
            if let day = day {
                let date = dayDate(day: day, month: month) ?? Date()
                let coverage = byDate[date]
                let isToday = calendar.isDate(date, inSameDayAs: Date())

                Text("\(day)")
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(coverage == nil
                                  ? Color(.systemGray5)
                                  : Color.green.opacity(Double(coverage!) / 100))
                    )
                    .overlay(
                        // Subtle ring on today — kept thin so it does
                        // not fight the coverage fill underneath.
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(isToday ? Color.accentColor : .clear, lineWidth: 1.5)
                            .padding(2)
                    )
                    .foregroundStyle(coverage == nil || coverage! < 50 ? Color.primary : Color.white)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("calendar-day-\(day)")
                    .accessibilityValue(coverage.map { "\($0)" } ?? "")
                    .onTapGesture { cycleDay(date: date) }
            } else {
                Text("")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }


    
    // MARK: - Snabbfyll
    
    private struct WeekdayChip: Identifiable {
        let weekday: Int
        let label: String
        var id: Int { weekday }
    }
    
    /// Copy the displayed month to the following months. Shown above
    /// the calendar grid so it is tied to the month being viewed.
    private var copyMonthMenu: some View {
        Menu {
            Button(EconomyLocale.isSwedish ? "Nästa månad" : "Next month") { copyMonth(toNextMonths: 1) }
            Button(EconomyLocale.isSwedish ? "Nästa 3 månader" : "Next 3 months") { copyMonth(toNextMonths: 3) }
            Button(EconomyLocale.isSwedish ? "Nästa 6 månader" : "Next 6 months") { copyMonth(toNextMonths: 6) }
        } label: {
            Label(EconomyLocale.isSwedish ? "Kopiera" : "Copy", systemImage: "doc.on.doc")
                .font(.footnote)
                .bold()
        }
        .buttonStyle(.bordered)
        .disabled(!displayedMonthHasPlan)
        .accessibilityIdentifier("calendar-copy-month")
    }
    
    private var quickFill: some View {
        VStack(spacing: 8) {
            // Välj vilka veckodagar som ska fyllas
            HStack(spacing: 6) {
                ForEach(weekdayChips) { chip in
                    let isOn = weekdayPattern.contains(chip.weekday)
                    Button(action: {
                        if isOn {
                            weekdayPattern.remove(chip.weekday)
                        } else {
                            weekdayPattern.insert(chip.weekday)
                        }
                    }) {
                        Text(chip.label)
                            .font(.caption)
                            .bold()
                            .frame(width: 42, height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(isOn ? Color.accentColor : Color(.systemGray5))
                            )
                            .foregroundStyle(isOn ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            
            HStack(spacing: 8) {
                Menu {
                    Button(EconomyLocale.isSwedish ? "Vardagar (mån–fre)" : "Weekdays (Mon–Fri)") { weekdayPattern = [2, 3, 4, 5, 6] }
                    Button(EconomyLocale.isSwedish ? "Hela veckan (7 dagar)" : "Whole week (7 days)") { weekdayPattern = [1, 2, 3, 4, 5, 6, 7] }
                    Button(EconomyLocale.isSwedish ? "Bara helger (lör–sön)" : "Weekends only (Sat–Sun)") { weekdayPattern = [1, 7] }
                } label: {
                    Label(EconomyLocale.isSwedish ? "Mönster" : "Pattern", systemImage: "calendar.badge.clock")
                        .font(.footnote)
                }
                
                Button(action: fillMonth) {
                    Text(EconomyLocale.isSwedish ? "Fyll månad" : "Fill month")
                        .font(.footnote)
                        .bold()
                }
                .buttonStyle(.bordered)
                .disabled(weekdayPattern.isEmpty)
                
                Button(action: { showClearConfirmation = true }) {
                    Text(EconomyLocale.isSwedish ? "Rensa" : "Clear")
                        .font(.footnote)
                        .bold()
                        .foregroundStyle(.pink)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("calendar-clear-month")
                .confirmationDialog(
                    EconomyLocale.isSwedish ? "Rensa månaden?" : "Clear this month?",
                    isPresented: $showClearConfirmation
                ) {
                    Button(EconomyLocale.isSwedish ? "Rensa" : "Clear", role: .destructive) {
                        clearMonth()
                    }
                    .accessibilityIdentifier("calendar-clear-confirm")
                    Button(EconomyLocale.isSwedish ? "Avbryt" : "Cancel", role: .cancel) {}
                } message: {
                    Text(EconomyLocale.isSwedish
                        ? "Alla planerade dagar den här månaden tas bort."
                        : "All planned days this month will be removed.")
                }
            }
        }
    }
    
    // MARK: - Sammanfattning
    
    private func summary(byDate: [Date: Int]) -> some View {
        let monthDays = byDate.filter { calendar.isDate($0.key, equalTo: displayedMonth, toGranularity: .month) }
        // Viktade dagar: uttag i procent (en dag på 50 % = 0,5 dagar)
        let monthDagar = Double(monthDays.values.reduce(0, +)) / 100
        let totalDagar = Double(byDate.values.reduce(0, +)) / 100
        let full = totalDagar >= Double(budget)
        
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(EconomyLocale.isSwedish ? "Planerade dagar" : "Planned days")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(EconomyLocale.isSwedish ? "\(daysText(monthDagar)) denna månad · \(daysText(totalDagar)) totalt" : "\(daysText(monthDagar)) this month · \(daysText(totalDagar)) total")
                    .font(.footnote)
                    .bold()
            }
            
            ProgressView(value: min(totalDagar, Double(budget)), total: Double(budget))
                .tint(full ? .red : .accentColor)
            
            HStack {
                Text(EconomyLocale.isSwedish ? "\(daysText(Double(budget) - totalDagar)) dagar kvar av \(budget)" : "\(daysText(Double(budget) - totalDagar)) days left of \(budget)")
                    .font(.caption)
                    .foregroundStyle(full ? .red : .secondary)
                Spacer()
                if let dagslön = dagslön, dagslön > 0, !monthDays.isEmpty {
                    Text("≈ \(kr(projectedMonth(dagslön: dagslön, monthDays: monthDays))) \(Locale.current.currencySymbol ?? "kr") \(EconomyLocale.isSwedish ? "denna månad" : "this month")")
                        .font(.caption)
                        .bold()
                }
            }
            
            if dagslön == nil {
                Text(EconomyLocale.isSwedish ? "Beräknar automatiskt när underlaget finns" : "Calculates automatically once the basis is set")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemGroupedBackground)))
    }
    
    /// 142 → "142", 142,5 → "142,5"
    private func daysText(_ d: Double) -> String {
        d == d.rounded() ? String(Int(d)) : String(format: "%.1f", d).replacingOccurrences(of: ".", with: ",")
    }
    
    private func projectedMonth(dagslön: Int, monthDays: [Date: Int]) -> Int {
        monthDays.values.reduce(0) { sum, coverage in
            sum + Int(Double(dagslön) * Double(coverage) / 100)
        }
    }
    
    // MARK: - Legend
    
    private var legend: some View {
        VStack(spacing: 4) {
            HStack(spacing: 12) {
                ForEach(DayPlans.levels.reversed(), id: \.self) { level in
                    HStack(spacing: 3) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.green.opacity(Double(level) / 100))
                            .frame(width: 12, height: 12)
                        Text(DayPlans.hoursForLevel[level] ?? "")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Text(EconomyLocale.isSwedish ? "Tryck på en dag för att ändra" : "Tap a day to change it")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .accessibilityIdentifier("calendar-legend-hint")
        }
    }
    
    // MARK: - Data & åtgärder
    
    /// Mån–sön, ISO-ordning (måndag först, som i griden)
    private var weekdaySymbols: [String] {
        ["M", "T", "O", "T", "F", "L", "S"]
    }
    
    /// Mån–sön, med kalender-veckodagsnummer (1 = söndag)
    private var weekdayChips: [WeekdayChip] {
        EconomyLocale.isSwedish
            ? [WeekdayChip(weekday: 2, label: "Mån"),
               WeekdayChip(weekday: 3, label: "Tis"),
               WeekdayChip(weekday: 4, label: "Ons"),
               WeekdayChip(weekday: 5, label: "Tor"),
               WeekdayChip(weekday: 6, label: "Fre"),
               WeekdayChip(weekday: 7, label: "Lör"),
               WeekdayChip(weekday: 1, label: "Sön")]
            : [WeekdayChip(weekday: 2, label: "Mon"),
               WeekdayChip(weekday: 3, label: "Tue"),
               WeekdayChip(weekday: 4, label: "Wed"),
               WeekdayChip(weekday: 5, label: "Thu"),
               WeekdayChip(weekday: 6, label: "Fri"),
               WeekdayChip(weekday: 7, label: "Sat"),
               WeekdayChip(weekday: 1, label: "Sun")]
    }
    
    private var displayedMonth: Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: selectedDate)) ?? Date()
    }
    
    private var monthYearString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        formatter.locale = Locale.autoupdatingCurrent
        return formatter.string(from: displayedMonth)
    }
    
    private func daysInCurrentMonth(for month: Date) -> [Int?] {
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let firstWeekday = calendar.component(.weekday, from: month)
        let offset = (firstWeekday - 2 + 7) % 7 // ISO: måndag = 1
        return Array(repeating: nil, count: offset) + Array(range)
    }
    
    /// Månadens dagar uppdelade i veckor (7 kolumner per rad)
    private func calendarWeeks(for month: Date) -> [[Int?]] {
        var days = daysInCurrentMonth(for: month)
        while days.count % 7 != 0 {
            days.append(nil)
        }
        return stride(from: 0, to: days.count, by: 7).map { i in
            Array(days[i ..< i + 7])
        }
    }
    
    private var planByDate: [Date: Int] {
        var result: [Date: Int] = [:]
        for plan in DayPlans.load(from: plannedDays, calendar: calendar) {
            result[plan.date] = plan.coverage
        }
        return result
    }
    
    /// Tryck: tom → 100 % → 75 % → 50 % → 25 % → tom
    /// Ökning förbjuds om det skulle ta slut på tilldelade dagar (budgeten).
    private func cycleDay(date: Date) {
        fillNotice = nil
        var byDate = planByDate
        let current = byDate[date] ?? 0
        let next: Int? = current == 0 ? 100 : (current == 25 ? nil : current - 25)
        
        if current == 0, totalPct(byDate) + 100 > budget * 100 {
            blockedTaps += 1
            return
        }
        byDate[date] = next
        setPlannedDays(DayPlans.save(byDate.map { DayPlan(date: $0.key, coverage: $0.value) }, calendar: calendar))
    }
    
    /// Totalt uttag i procentenheter (en dag på 100 % = 100, på 50 % = 50)
    private func totalPct(_ byDate: [Date: Int]) -> Int {
        byDate.values.reduce(0, +)
    }
    
    /// Fyller månadens tomma dagar enligt mönstret, utan att överskrida budgeten.
    /// Dagar som inte ryms helt fylls med det högsta uttag som finns kvar.
    /// Tar budgeten slut mitt i månaden fylls ändå det som ryms och en avisering
    /// visas — tidigare avbröts hela fyllningen tyst när inget uttag rymdes.
    private func fillMonth() {
        guard !weekdayPattern.isEmpty,
              let days = calendar.range(of: .day, in: .month, for: displayedMonth) else { return }
        var byDate = planByDate
        var total = totalPct(byDate)
        var skipped = 0
        for day in days {
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: displayedMonth) else { continue }
            guard weekdayPattern.contains(calendar.component(.weekday, from: date)), byDate[date] == nil else { continue }
            guard let level = DayPlans.levels.last(where: { total + $0 <= budget * 100 }) else {
                skipped += 1
                continue
            }
            byDate[date] = level
            total += level
        }
        fillNotice = skipped > 0
            ? (EconomyLocale.isSwedish
                ? "Budgeten räckte inte till alla dagar — \(skipped) \(skipped == 1 ? "dag lämnades tom" : "dagar lämnades tomma")."
                : "Not enough days left in the budget — \(skipped) \(skipped == 1 ? "day left empty" : "days left empty").")
            : nil
        setPlannedDays(DayPlans.save(byDate.map { DayPlan(date: $0.key, coverage: $0.value) }, calendar: calendar))
    }
    
    private func clearMonth() {
        fillNotice = nil
        var byDate = planByDate
        byDate = byDate.filter { !calendar.isDate($0.key, equalTo: displayedMonth, toGranularity: .month) }
        setPlannedDays(DayPlans.save(byDate.map { DayPlan(date: $0.key, coverage: $0.value) }, calendar: calendar))
    }

    private var displayedMonthHasPlan: Bool {
        planByDate.keys.first { calendar.isDate($0, equalTo: displayedMonth, toGranularity: .month) } != nil
    }

    /// Copies the displayed month's plan to the next `count` months,
    /// day-of-month by day-of-month (day 1 → day 1, etc.), skipping
    /// days that don't exist in the target month. Only empty days in
    /// the target months are filled (existing entries are kept), and
    /// the global budget still applies, so copying stops filling once
    /// the budget is used up.
    private func copyMonth(toNextMonths count: Int) {
        var byDate = planByDate
        var total = totalPct(byDate)
        let sourceDays = byDate.filter { calendar.isDate($0.key, equalTo: displayedMonth, toGranularity: .month) }
        guard !sourceDays.isEmpty else { return }
        for offset in 1...count {
            guard let targetMonth = calendar.date(byAdding: .month, value: offset, to: displayedMonth),
                  let days = calendar.range(of: .day, in: .month, for: targetMonth) else { continue }
            for day in days {
                guard let sourceDate = calendar.date(byAdding: .day, value: day - 1, to: displayedMonth),
                      let level = sourceDays[sourceDate] else { continue }
                guard let targetDate = calendar.date(byAdding: .day, value: day - 1, to: targetMonth),
                      byDate[targetDate] == nil else { continue }
                guard total + level <= budget * 100 else { continue }
                byDate[targetDate] = level
                total += level
            }
        }
        setPlannedDays(DayPlans.save(byDate.map { DayPlan(date: $0.key, coverage: $0.value) }, calendar: calendar))
    }
    
    private func dayDate(day: Int, month: Date) -> Date? {
        calendar.date(byAdding: .day, value: day - 1, to: month)
    }


    
    private func kr(_ amount: Int) -> String {
        formatter.string(from: NSNumber(value: amount)) ?? "0"
    }
}

struct PlanningCalendar_Previews: PreviewProvider {
    static var previews: some View {
        PlanningCalendar()
    }
}

#endif
