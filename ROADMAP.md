# Roadmap

Status as of 2026-12-25. Sources: `docs/` reviews (2026-12-21 UX,
2026-12-22 cohesiveness) and the ruler investigation. Both reviews
predate several fixes that landed afterwards — items below are
marked by their fixing commit, verified in code, not by review date.

## v1.0 — submitted 2026-12-25 (awaiting review)

Submitted to App Store review on 2026-12-25 (iOS app + Riksdaler
Pro IAP). Remaining unchecked items below were deferred to v1.1;
see `docs/v1.1-tracker.md` for verified status of each.

- [ ] **App Store Connect descriptions**: check/edit the actual
      store text for "Skuldfri" → Lån and "F-kassa" → föräldrapenning.
      No `fastlane/`/`metadata/` in the repo and no ASC access from
      here — needs the user in App Store Connect. In-app strings were
      fixed in `6986451`.
- [ ] Rename `SalaryInputView.swift` → `SalaryInput2.swift`.
      Verified 2026-12-25: the file is alive — it contains
      `SalaryInput2`, used by `NewContentView`. Not dead; rename
      only. Tracked as v1.1 item 1.
- [x] Member picker in the top bar (3eb931c).
- [x] Loan ränta/amortering split in manual categories (5e856f3).
- [x] Barnbidrag same-month postings summed to 2× (395b912).
- [x] Default categories from import and Budget (25866c0).
- [x] Budget clear (all / income only / expenses only, confirmed)
      (29a1b9e).
- [x] Loan year-card rates + start month (29a1b9e).
- [x] Föräldrapenning: title in top bar; drag-paint off by default
      (81f4868).
- [x] Debug Pro toggle removed — StoreKit only (f061a72).
- [x] Rename Ekonomi → Riksdaler everywhere (6cfca55).
- [x] Skuldfri math decoupled from iOS-only UI; `swift test` green
      (48db222).
- [x] `mönsterPerMånad` +3 double-count; stale-result handling in
      Föräldrapenning; single 4.348 weeks/month constant; flat-30%
      dagslön tax documented as estimate (SFS 2010:110 2 kap. 22 §).
- [x] Bilingual SettingsView + PlanningCalendar.

## Post-v1.0

- [ ] **SlidingRuler macOS port.** Investigation done, implementation
      deferred. See `docs/ruler-macos-port-2026-12-23.md`.
- [x] **Households decision** (cohesiveness gap 1): resolved by
      scoping — `HouseholdDataFiles` gives each household its own
      `categories-<id>.data` / `loans-<id>.data`, with legacy-file
      migration, copy-on-create, and delete. Wired into BudgetStore
      and LoanData.
- [x] **Parental leave for two people** (gap 2):
      `upsertParentalBenefit` by member id in EconomyStore.
- [x] **Household overview** (gap 4): `OverviewView` (Hem tab)
      shows month projection, income, expenses and totals from
      `EconomyValues`.
- [x] Onboarding consolidated (gap 5): single `GuidedTour` in
      `OverviewFeature`.
- [ ] **One income model** (gap 3): needs re-scoping. Verified
      2026-12-25: no `netSalaryMonthly` exists anywhere — the store
      is already snapshot-only (`pendingIncomeSnapshots` in
      EconomyStore). The live tax calc lives only in SalaryFeature
      views. Check whether any real duplication remains before
      building anything. Tracked as v1.1 item 4.
- [ ] Surface tax-data "last fetched" in the Inkomst tab (gap 6).
      Currently in Settings only.
- [ ] **Pension savings estimate.** Public pension is
      generalizable: 16 % inkomstpension + 2.5 % premiepension on
      pensionable income, capped at 7.5 inkomstbasbelopp (IBB;
      83 400 kr for 2026 — not prisbasbelopp). Pure math core
      written 2026-12-25 (`PensionEstimate` in EconomyKit); UI not
      yet built.
      Company pension is not generalizable as a single rate — offer
      presets (ITP 2 / KAP-KL age-banded rates) plus a custom %,
      stored per member. Private pension (tilläggspension) is fully
      individual: manual monthly amount only. Show the estimate as
      an informational line on the Inkomst tab, not part of net pay.
- [ ] **Future simulation (what-if projection).** Grow income and
      expenses over N years by user-set inflation / salary-growth
      assumptions and show how the monthly surplus evolves. Pure-math
      projector in EconomyKit/SkuldfriCore (SkuldfriCore already
      projects loan years), read-only scenario view. Frame as
      "what-if", not a forecast. Depends on the one-income-model gap
      closing first, so the income side has a single source of truth.

## v1.1 (planning)

Verified candidate list lives in `docs/v1.1-tracker.md` (re-verified
against code 2026-12-25): rename `SalaryInputView`, "last fetched"
in the Inkomst tab, pension savings estimate, one-income-model
re-scope, future simulation (what-if projection), SlidingRuler
macOS port. Nothing is locked yet.

## Later / maybe

- US/UK markets — see `docs/us-uk-market.md` (tax tables, parental
  leave rules, currency; large effort, separate project).
- Per-member salary model vs. dropping the header pick (UX priority
  2) — the picker moved to the nav bar, but the underlying model
  question is still open.

## Deferred decisions (do not silently resolve)

- Per-member salary vs. dropping the header pick — see above.
- US/UK scope and timing — no decision yet.
