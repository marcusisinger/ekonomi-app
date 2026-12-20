# Riksdaler — Swedish household-economy app

One iOS app (public name **Riksdaler**, bundle id `com.isinger.Riksdaler`) that
consolidates three earlier apps into a single tab bar. The integration phase is
complete: all four tabs render real, working views and share state through
`EconomyKit`.

## Tabs

| Tab | Package | What it does |
|---|---|---|
| **Lön** | `SalaryFeature` | gross → net salary after tax & union fees, parental-benefit days (salary ruler + tax table) |
| **F-kassa** | `SalaryFeature` | parental-insurance (föräldrapenning) payout calculator |
| **Budget** | `BudgetFeature` | household budget with categories/subcategories and balance chart |
| **Skuldfri** | `SkuldfriFeature` | debt-payoff planner with amortization/annuity tips |

## Shared code — `Packages/EconomyKit`

- `EconomyStore` / `EconomyStoreModel`: shared observable store for the values
  that cross tab boundaries (net salary, loan payment, remaining debt, budget
  balance, parental leave).
- `EconomyInsights`: pure helpers used by the Budget tab — **linked budget rows**
  (salary/loan/parental-leave amounts pulled live from the store), the
  loan-payment-as-%-of-net-salary line, and **surplus suggestions** ("you have a
  positive balance — consider extra amortization"), which can also request a tab
  switch.
- `CategorySymbols`, `Localization`: shared symbols and locale helpers.

## Layout

```
App/Sources/             app target: entry point (RootTabView), Settings sheet
Packages/EconomyKit/     shared store + insights (SwiftUI-free, Linux-testable)
Packages/SalaryFeature/  Lön + F-kassa views, tax core, CalcSettings
Packages/BudgetFeature/  Budget module
Packages/SkuldfriFeature/ Skuldfri module
Packages/SlidingRuler/   vendored salary-ruler component
Packages/CircularProgress/ vendored ring component
project.yml              XcodeGen spec (generates Ekonomi.xcodeproj)
```

## Building

The `.xcodeproj` is generated, not committed. On a Mac:

```sh
brew install xcodegen
xcodegen generate
open Ekonomi.xcodeproj   # scheme "Ekonomi"
```

Unit tests for the pure calculation cores run with plain SwiftPM (also on Linux):

```sh
for p in EconomyKit SalaryFeature BudgetFeature SkuldfriFeature; do
  (cd Packages/$p && swift test)
done
```

## Launch arguments (screenshots / UI tests)

- `-EkSeed` — fill the store with plausible demo values (linked rows, % line,
  surplus banner visible without data entry).
- `-EkTab N` — preselect a tab (0=Lön, 1=F-kassa, 2=Budget, 3=Skuldfri).
- `-EkSkipOnboarding` — pre-mark onboarding as seen.
- `-EkSettings` — open the Settings sheet shortly after launch.

## CI

GitHub Actions (`.github/workflows/ci.yml`): `swift test` for all four packages
on Ubuntu, then `xcodegen generate` + unsigned iOS Simulator build on macOS.

## License

PolyForm Noncommercial 1.0.0 — see [LICENSE](LICENSE).
