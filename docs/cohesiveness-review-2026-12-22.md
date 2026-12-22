# Cohesiveness review — 2026-12-22

Scope: whole app (Inkomst, Budget, Lån, Inställningar) and the shared
`EconomyKit` spine. Successor to `docs/ux-review-2026-12-21.md` (a dated
snapshot — several of its items, e.g. bilingual Settings/PlanningCalendar,
have since been fixed).

## The thread

Money in → money planned → debt down. Inkomst computes net salary /
parental benefit per household member; Budget pulls those amounts in as
linked rows (loans, parental leave) or decoupled snapshots (net salary);
Lån publishes loan payments (with interest/principal split) and remaining
debt back into the shared store. The Budget top shows a month card,
balance chart, and a surplus banner that steers a positive balance toward
extra amortization. Parental leave auto-pauses that person's salary rows.

Pro gating is coherent: free = manual budget, one loan, one household,
basic F-kassa; Pro = linked rows, statement import, extra loans and
households, F-kassa monthly breakdown.

## Known gaps (priority order)

1. **Households are half-real.** Budget persists one global
   `categories.data` and loans one global `loans.data` — neither is
   scoped by household. Switching households only changes the income
   member context and the header name; budget and loans are identical
   for every household. Yet the paywall sells "unlimited households"
   and Settings gates a second household behind Pro. Decide: scope the
   data files per household (with migration for existing users), or
   drop the multi-household claim and treat "household" as a member
   list. Until decided, this is the main promise/data mismatch.
2. **Parental leave remembers only one person.** `FkassaView` replaces
   `parentalLeaveByPerson` with just the selected member on each
   calculation, and `reset()` clears everyone. Two parents on leave
   simultaneously lose the first person's benefit, which the Budget
   link picker and salary-pause logic depend on. Should be an upsert
   by member id.
3. **Two income models.** Salary publishes a live `netSalaryMonthly`
   (used for the "% of net salary" line and legacy linked rows, which
   `decouplingSalaryRows` now freezes on load), and separately offers
   a decoupled snapshot button. The add-menu no longer offers a salary
   link, so the live mechanism survives only as a shadow — the %
   line can disagree with the snapshot actually in the budget. Pick
   one model (snapshots fit multiple earners better) and remove the
   remnants, or restore a real salary link from Budget.
4. **No household overview.** No screen shows total household net
   income (sum of members), loan payments, budget balance and
   remaining debt together. The Budget month card is the closest
   thing to a home screen. The pieces (`percentOfNetSalary`,
   `surplusSuggestion`) exist in `EconomyInsights` but live scattered
   in individual views.
5. **Onboarding is duplicated and tab-dependent.** `SalaryFeature`
   and `SkuldfriFeature` each have their own `OnboardingView` /
   `OnboardingViewModel`, sharing the `hasShownOnboarding` flag. Which
   welcome appears depends on the first tab opened; the "features"
   onboarding only lives in the salary view. Consolidate into
   `EconomyKit` (or the App target) and show it once at app entry.
6. **Tax-data freshness lives in Settings**, far from the Lön tab
   where the tax table is used. Acceptable, but the user may never
   notice stale API data. Consider surfacing "last fetched" in Inkomst.

## Things that are fine (checked 2026-12-22)

- Manual pause of a budget subcategory row (plus automatic pause
  while on parental leave).
- Statement (CSV) import: Pro-gated, generic parser, recurring
  expense suggestions, never crashes on bad input.
- Localization: Swedish/English via `EconomyLocale.isSwedish`
  throughout, including Settings and PlanningCalendar.
- Salary snapshots from Inkomst are decoupled and per-person, so
  multiple earners can coexist in Budget.
