# Ekonomi — consolidated Swedish household-economy app (WIP)

One iOS app with three modules, merging three separate apps:

| Module | Origin | What it does |
|---|---|---|
| **Lön** (`SalaryFeature`) | fkassa-app | gross → net salary after tax & union fees, parental-benefit days |
| **Budget** (`BudgetFeature`) | budget-app | household budget with categories/subcategories and balance view |
| **Skuldfri** (`SkuldfriFeature`) | loan-app | debt-payoff planner with amortization/annuity tips |

Shared UI/locale code lives in `EconomyKit`.

## Layout

```
App/Sources/            app target: entry point + tab root (XcodeGen sources)
Packages/EconomyKit/    shared code (CategorySymbols, locale helpers)
Packages/SalaryFeature/ Lön module — includes the real tax core (Skatt.swift)
Packages/BudgetFeature/ Budget module
Packages/SkuldfriFeature/ Skuldfri module
project.yml             XcodeGen spec (generates Ekonomi.xcodeproj)
```

## Building

The `.xcodeproj` is generated, not committed. On a Mac:

```sh
brew install xcodegen
xcodegen generate
open Ekonomi.xcodeproj
```

## Status

- Real code already moved in: `Skatt.swift` (tax calculation, from fkassa-app),
  `CategorySymbols.swift` (from budget-app), locale helper (from loan-app).
- The three feature views are placeholder shells; each file lists the exact
  views still to port from its origin repo.
- No App Store / IAP wiring yet.

## License

PolyForm Noncommercial 1.0.0 — see [LICENSE](LICENSE).
