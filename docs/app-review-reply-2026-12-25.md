# App Review reply — v1.0 (2026-12-25)

Submission ID: d546a51a-b5b5-41b4-985a-c436cff4ab47
Guideline 2.1 — Information Needed.

**How to use this:** paste the block under "Notes text" into App
Store Connect → App Review Information → Notes, and send the same
text as the reply to the review message. The recording (item 1)
must be made by Marcus on a physical device with the latest iOS —
a simulator recording does not satisfy the request. Script below.

---

## Notes text (paste-ready)

Riksdaler is a household economy planner for Sweden, with three
main areas: Inkomst (income), Budget (monthly expenses) and Lån
(loans). It is bilingual (Swedish and English). All data is stored
locally on the device. There are no accounts, no login, no
registration, no user-generated content, and no tracking or
analytics.

1. Recording: two clips attached. Clip 1 starts from launching
   the app and walks through onboarding, income (net salary and
   parental leave), budget, loans, and the Pro paywall. Clip 2
   shows the sandbox purchase of Riksdaler Pro.

2. Purpose and audience: Swedish households who want to see, in
   one place, what their net salary is, what parental-leave income
   looks like, what their monthly budget is, and how their loans
   amortize. It is a single combined planner (income, budget,
   loans and parental-leave planning, with budget rows linkable to
   a person or loan), not a single-purpose calculator. The app
   calculates net pay from the official Swedish tax tables and
   shows a loan payback schedule, so users can plan ahead instead
   of guessing.

3. Setup: no account or login is required. Launch the app, choose
   a language in onboarding, then go to the Inkomst tab, set a
   gross salary (sliding ruler), pick a municipality and church
   membership — net pay is calculated immediately. Budget and
   Lån are free-form inputs with no sample files needed. For the
   Pro purchase, use the App Store sandbox account.

4. External services: three Swedish public, read-only APIs, no
   API keys, and no user data is sent to them:
   - Skatteverket via Entryscape (skatteverket.entryscape.net) —
     official tax tables and municipal tax rates.
   - SCB, Statistics Sweden (api.scb.se) — base amounts
     (prisbasbelopp).
   - Riksbank (api.riksbank.se) — reference interest rate.
   Fetched data is cached on the device, so the app also works
   offline with previously fetched data. The only other service
   is StoreKit for the one-time Pro purchase. No analytics,
   advertising, or other third-party SDKs.

5. Regional differences: the tax and benefit rules are Swedish by
   nature, so the calculations use Swedish tables regardless of
   the device's region. The interface is available in Swedish and
   English and behaves consistently in all regions.

6. Regulated industries / protected material: Riksdaler is not a
   bank, tax authority, or financial-services provider; it is an
   informational planning tool and does not provide financial
   advice. All data shown comes from the public government APIs
   listed above; no protected third-party material is used.

7. In-App Purchase: "Riksdaler Pro" (com.isinger.Riksdaler.pro)
   is a one-time, non-consumable purchase for 99 SEK. It unlocks:
   unlimited households and members; linked budget rows (loans,
   parental leave); per-year interest and multiple loans; and the
   parental-leave planning calendar with monthly breakdown. There
   are no subscriptions and no consumables.

---

## Recording script — clip 2: sandbox purchase (~30 seconds)

1. Open Settings → Riksdaler Pro (paywall). The "days of trial
   left" banner is expected on a device that has launched the
   app; the "Buy once" button is still shown below it.
2. Tap "Buy once" and complete the purchase with the App Store
   sandbox account. Show the confirmation and the paywall
   closing (Pro unlocked).

## Recording script (physical device, latest iOS, ~60–90 seconds)

1. Launch the app from the home screen. Show onboarding; choose
   a language and continue.
2. Inkomst tab: set a gross salary with the sliding ruler, pick a
   municipality. Show the computed net salary and the tax
   breakdown. (Optional: open the parental-leave section and
   change the leave type once.)
3. Budget tab: add one expense; show the monthly total.
4. Lån tab: add a loan (amount, interest, term); show the
   payback/amortization view.
5. Settings → Pro: show the paywall with the four Pro features.
   Tap the purchase button with the sandbox account and show the
   Pro features unlocked (e.g. the planning calendar).
6. Back to Hem (home): show the overview summary.

Tip: record in portrait, steady, with the status bar visible so
the device and OS are obvious. Screen Recording is in the Control
Center — start it before launching the app.
