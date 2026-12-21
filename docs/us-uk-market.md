# US/UK market — what would need to change

Status: research note only. The app is Swedish-first (`EconomyLocale.isSwedish`
ternaries, `Locale.current` currency). Budget and loan math are already
generic. The salary and parental-leave features are deeply Swedish.

## What transfers as-is

- **Budget** — categories, linked income rows, surplus suggestion. Currency
  already follows the device locale; only `kr/mån` suffixes and seed data
  ("Nettolön", "Ränta") are Swedish-flavoured.
- **Loans** — amortization, interest-by-year, payoff date. The 30 % interest
  deduction ("skatteåterbäring") block is already gated to `isSwedish`.
  US/UK mortgage interest is generally *not* deductible for personal
  residences (US: only for second homes/HELOC in some cases; UK: no
  deduction, only relief at source for landlords) — keep gated off.
- **Households/members, settings UI, onboarding** — already bilingual.

## US — salary tab

Replace the Skatteverket tax-table fetch entirely. There is no municipal
table and no kyrka.

- **Federal tax**: progressive brackets (7 rates, 2026 single filer standard
  deduction $16,100). Filing status matters: single, married filing jointly,
  head of household — not just a `kolumn` number.
- **State tax**: 50 states, some with no income tax (TX, FL, …), some flat
  (PA, NC), some progressive (CA, NY). Needs a per-state table or a
  "state rate %" manual input; no public API equivalent of Skatteverket.
- **FICA**: Social Security 6.2 % up to the wage base + Medicare 1.45 %
  (plus 0.9 % surtax above $200k/$250k). This is the closest analogue to
  Sweden's socialavgift, but it comes out of *gross* pay, not on top.
- **Withholding**: W-4 allowances / "dependents" drive paycheck tax, not the
  table alone. A "take-home" estimate needs an assumption (e.g. standard
  deduction, no adjustments). 401(k)/HSA pre-tax contributions reduce
  taxable income — worth a single optional input.
- **Currency/format**: USD, decimal point, $1,234.56. `kr` strings and
  `String(format: "%.1f").replacingOccurrences(of: ".", with: ",")` in
  `daysText` need locale handling.
- **Year**: US tax year = calendar year; brackets change each January
  (inflation-adjusted). The `år` picker stays, data source becomes a bundled
  JSON per year, not an API.

## US — parental leave tab

Sweden's Föräldrapenning (480 days, 80 % of SGI) has no federal equivalent.

- Federal: **FMLA — 12 weeks unpaid**, job-protected, employers with 50+
  employees. Default take-home during leave = 0.
- Paid leave is state-by-state: ~14 states + DC run paid family leave
  (e.g. CA, NY, WA, NJ — typically 55–70 % of weekly wage, capped, funded
  by payroll tax). A US version would need a state picker + wage-replacement
  % and cap, or a simple "employer pays X % for N weeks" manual model.
- Keep the calendar/day-planner UI — it maps well onto state programs'
  day counts.

## UK — salary tab

- **PAYE**: personal allowance £12,570 (2025/26), then 20 % basic, 40 %
  higher, 45 % additional. Scotland and Northern Ireland have their own
  rates. No municipal tax.
- **National Insurance (Class 1)**: employee 8 % above the primary threshold
  (~£12,570), 2 % above the upper earnings limit (~£50,270). Similar
  position to FICA.
- **Student loan repayments** (Plan 1/2/4/5, 9 % above threshold) — common
  enough to be worth an optional toggle.
- **Pension**: auto-enrolment, minimum 5 % employee / 3 % employer
  (salary sacrifice reduces tax + NI). Optional input, like 401(k).
- Data source: bundled JSON per tax year (6 April – 5 April), HMRC rates
  page. No public tax-table API.

## UK — parental leave tab

- **Statutory Maternity Pay (SMP)**: 90 % of average weekly earnings for the
  first 6 weeks, then the lower of 37.43 £/week (2025/26) or 90 % of
  earnings, for up to 33 more weeks (39 total). Shared Parental Pay (ShPP)
  similar flat rate. Statutory Paternity/Adoption Pay: flat rate, 1–2 weeks.
- Model: weeks picker + average weekly earnings → same shape as the
  dagpenning calc, just a different rate schedule and flat-rate floor
  instead of the 250 kr grundnivå.

## Shared work for both markets

1. **Country switch** in Settings (Sweden / US / UK), stored once, driving
   all `isSwedish` ternaries — replace `EconomyLocale.isSwedish` with a
   `region` enum so a third market does not need another boolean.
2. **Bundled tax data** per year/country (JSON), since no Skatteverket-like
   public API exists for US/UK. Keep the API path only for Sweden.
3. **Currency & number formatting** via `Locale.current` everywhere;
   remove hardcoded `kr`, `kr/mån`, decimal-comma hacks.
4. **Remove Sweden-only settings**: kommun picker, kyrkoavgift toggle,
   prisbasbelopp, referensränta (Riksbank API), fackens föräldralön.
   Replace with state (US) / nation (UK) pickers.
5. **Onboarding copy** per country; keep the "not connected to any
   authority" disclaimer.
6. **Pro gating** unchanged — StoreKit is region-independent.

## Effort estimate

Budget + loans: ~1 day (string/currency cleanup). Salary calc: 2–3 days
per country (bracket/state tables + tests). Parental leave: 1–2 days per
country. Main risk is keeping tax data current — US brackets are published
each autumn, UK rates each March/Autumn Budget.
