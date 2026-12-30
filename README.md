# Riksdaler — Swedish household-economy app

One iOS app (public name **Riksdaler**, bundle id `com.isinger.Riksdaler`)
that consolidates three earlier apps into a single tab bar. The five tabs
share state through `EconomyKit`:

**Inkomst → Budget → Lån** — income is calculated, planned into a budget,
and loan payments feed back into that budget. See
[`docs/cohesiveness-review-2026-12-22.md`](docs/cohesiveness-review-2026-12-22.md)
for what is still only half-integrated (households, the live-vs-snapshot
income model, parental leave for two people).

## Tabs

| Tab | Package | What it does |
|---|---|---|
| **Hem** | `OverviewFeature` | Household overview with monthly projections, savings, and future-loan simulation |
| **Inkomst** | `SalaryFeature` | One tab, switched by a segmented control: **Nettolön** — gross → net salary after tax & union fees (salary ruler + tax table); **Föräldrapenning** — parental-insurance (föräldrapenning) payout calculator with a day-planning calendar |
| **Budget** | `BudgetFeature` | Household budget with categories/subcategories and a balance chart. Linked rows pull loan payments and parental benefit live from the shared store; net salary is added as decoupled snapshots from the Inkomst tab. Pro: statement (CSV) import with recurring-expense suggestions |
| **Lån** | `SkuldfriFeature` | Debt-payoff planner: amortization/annuity loans, interest by year, interest simulator, payoff tips |
| **Inställningar** | `App` | Pro/paywall, household & member management, salary & tax settings (kommun, tax column, church tax), tax/F-kassa API status |

## Shared code — `Packages/EconomyKit`

- `EconomyStore` / `EconomyStoreModel`: shared observable store for the
  values that cross tab boundaries (net salary, loan payments with
  interest/principal split, remaining debt, budget balance, parental
  leave per person, pending income snapshots, pending tab requests).
- `EconomyInsights`: pure helpers — **linked budget rows** (loan /
  parental-leave amounts pulled live from the store), the
  loan-payment-as-%-of-net-salary line, and **surplus suggestions**
  ("you have a positive balance — consider extra amortization"), which
  can also request a tab switch.
- `HouseholdStore`: households and members. Members drive income
  attribution (salary snapshots, parental-leave benefits); see the
  cohesiveness review for the current limits.
- `StoreManager` / `ProTrial`: Pro entitlement and trial handling.
- `CategorySymbols`, `Localization`: shared symbols and locale helpers.

## Layout

```
App/Sources/             app target: entry point (RootTabView, 5 tabs),
                         SettingsView
Packages/EconomyKit/     shared store + insights (SwiftUI-free, Linux-testable)
Packages/SalaryFeature/  Inkomst: Lön + F-kassa views, tax core, CalcSettings
Packages/BudgetFeature/  Budget module + statement (CSV) import
Packages/SkuldfriFeature/ Skuldfri module
Packages/SlidingRuler/   vendored salary-ruler component
Packages/CircularProgress/ vendored ring component
project.yml              XcodeGen spec (generates Riksdaler.xcodeproj)
```

## Building

The `.xcodeproj` is generated, not committed. On a Mac:

```sh
brew install xcodegen
scripts/generate.sh   # stamps build number from git, then runs xcodegen generate
open Riksdaler.xcodeproj   # scheme "Riksdaler"
```

Unit tests for the pure calculation cores run with plain SwiftPM (also on Linux):

```sh
for p in EconomyKit SalaryFeature BudgetFeature SkuldfriFeature OverviewFeature; do
  (cd Packages/$p && swift test)
done
```

## Launch arguments (screenshots / UI tests)

- `-EkSeed` — fill the store with plausible demo values (three loans, one
  auto-linked budget row, % line, surplus banner visible without data
  entry).
- `-EkTab N` — preselect a tab (0=Hem, 1=Inkomst, 2=Budget, 3=Lån, 4=Inställningar).
- `-EkSkipOnboarding` — pre-mark onboarding as seen.

## CI

GitHub Actions (`.github/workflows/ci.yml`): `swift test` for all five packages
on Ubuntu, then `xcodegen generate` + unsigned iOS Simulator build on macOS.

## License

PolyForm Noncommercial 1.0.0 — see [LICENSE](LICENSE).
