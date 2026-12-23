# Roadmap

Status as of 2026-12-23, HEAD `5f40031`. Sources: the two reviews in
`docs/` (`ux-review-2026-12-21.md`, `cohesiveness-review-2026-12-22.md`)
and the ruler investigation. Items fixed by a commit are noted as such;
re-check before starting anything marked "verify".

## v1.0 — in progress (polish & fixes only)

- [ ] Final App Store Connect wording pass (Lån, föräldrapenning).
- [ ] Verify UX-review priority items still open: `mönsterPerMånad`
      +3 double-count; stale-result handling in Föräldrapenning;
      confirm before `reset()` / household delete; unify 4.33/4.34
      and decide on flat-30% dagslön tax (document as estimate or
      use the tax table).
- [x] Member picker in the top bar (3eb931c).
- [x] Loan ränta/amortering split in manual categories (5e856f3).
- [x] Barnbidrag same-month postings summed to 2× (395b912).
- [x] Default categories from import and Budget (25866c0).
- [x] Budget clear button; loan year-card rates + start month (29a1b9e).
- [x] Föräldrapenning: title in top bar; drag-paint off by default (81f4868).
- [x] Debug Pro toggle removed — StoreKit only (f061a72).

## Post-v1.0

- [ ] **SlidingRuler macOS port.** Investigation done, implementation
      deferred. See `docs/ruler-macos-port-2026-12-23.md`.
- [ ] **Households decision** (cohesiveness gap 1, top priority):
      scope `categories.data` / `loans.data` per household with
      migration, or drop the "unlimited households" Pro claim.
- [ ] **Parental leave for two people** (gap 2): upsert
      `parentalLeaveByPerson` by member id instead of replacing with
      the selected member; `reset()` must not clear everyone.
- [ ] **One income model** (gap 3): pick snapshots (fits multiple
      earners) and remove the live `netSalaryMonthly` remnants, or
      restore a real salary link from Budget.
- [ ] Household overview screen (gap 4): total net income, loan
      payments, budget balance, remaining debt in one place.
- [ ] Consolidate the duplicated onboarding views into `EconomyKit`
      (gap 5); show once at app entry.
- [ ] Surface tax-data "last fetched" in the Inkomst tab (gap 6).
- [ ] Bilingual SettingsView + PlanningCalendar (UX priority 4).
- [ ] Remove dead `SalaryInput` (UX priority 5).

## Later / maybe

- US/UK markets — see `docs/us-uk-market.md` (tax tables, parental
  leave rules, currency; large effort, separate project).
- Anything found in a future cohesiveness/UX re-review.

## Deferred decisions (do not silently resolve)

- Per-member salary vs. dropping the header pick (UX priority 2).
  The member picker is now in the nav bar; the underlying
  per-member model question is still open.
