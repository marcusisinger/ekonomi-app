# Roadmap

Status updated 2027-01-01. The original 2026-12-25 review sources are
`docs/` reviews (2026-12-21 UX, 2026-12-22 cohesiveness) and the ruler
investigation. Current v1.1 status is tracked in `docs/v1.1-tracker.md`.
App Store Connect state still requires a manual check; code and Mac
build status are verified separately.

## v1.0 — submitted 2026-12-25

App Store Connect review state requires manual verification.

Submitted to App Store review on 2026-12-25 (iOS app + Riksdaler
Pro IAP). Remaining unchecked items below were deferred to v1.1;
see `docs/v1.1-tracker.md` for verified status of each.

- [ ] **App Store Connect descriptions**: check/edit the actual
      store text for "Skuldfri" → Lån and "F-kassa" → föräldrapenning.
      No `fastlane/`/`metadata/` in the repo and no ASC access from
      here — needs the user in App Store Connect. In-app strings were
      fixed in `6986451`.
      Additional ASC checks from the 2026-12-31 audit: trial IAP,
      Support URL, what's New, EULA, iPad support and privacy details.
- [x] Rename `SalaryInputView.swift` → `SalaryInput2.swift` (627ebb9).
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
- [x] **One income model** (gap 3): re-scoped and closed 2026-12-26.
      The store is snapshot-only; no second income source of truth
      remains. See `docs/v1.1-tracker.md`.
- [x] Surface tax-data "last fetched" in the Inkomst tab (27da7c4).
- [x] **Pension savings estimate.** Implemented in `PensionCard`
      with public/company pension estimates and per-member presets.
      Private pension is edited as a Budget `Sparande` row. See
      `docs/v1.1-tracker.md` and commit `356c9ad`.
- [x] **Future simulation (what-if projection).** Implemented as a
      Hem card with income growth, expense inflation, loan schedules
      and a year-by-year read-only view (d375a14).

## v1.1 (planning)

Detailed status lives in `docs/v1.1-tracker.md`. Items 1–5 are done;
item 6, the SlidingRuler macOS port, remains deferred. No additional
v1.1 scope is locked.

## Completed since the 2026-12-25 roadmap
- [x] Household placeholder and last-household behavior (9a87c78).
- [x] CSV import category selection (f6617f7).
- [x] Manual extra amortization and payoff savings (54a5f45).
- [x] Pro expiry unlinks linked rows while preserving values
      (7196fa0, 7e92fe4).
- [x] API consent status, cache count and confirmation
      (0a1dc87, dd9884f, 8b1098b).
- [x] Settings section titles and Pro pattern gating
      (70acf93, e72bb64).
- [x] Referensränta removed from the API catalog and privacy pages
      (7fcb190; gh-pages 560744f).
- [x] Household deletion instructions in the published privacy policy
      (gh-pages 182e4a4).

## Later / maybe

- US/UK markets — see `docs/us-uk-market.md` (tax tables, parental
  leave rules, currency; large effort, separate project).
- Per-member salary model vs. dropping the header pick (UX priority
  2) — the picker moved to the nav bar, but the underlying model
  question is still open.

## Deferred decisions (do not silently resolve)

- Per-member salary vs. dropping the header pick — see above.
- US/UK scope and timing — no decision yet.
