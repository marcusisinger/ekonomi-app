# App Store guideline audit — 2026-12-31

## Scope and source

Reviewed Apple's official App Review Guidelines at
`https://developer.apple.com/app-store/review/guidelines/` (page last updated
October 16, 2026), with emphasis on the guidelines relevant to Riksdaler:
Before You Submit, 1.5, 2.1, 2.3, 2.4, 2.5, 3.1.1, 4.2, 5.1.1, 5.2, and 5.6.

## Already completed in the previous review round

- Removed pricing/trial headlines from `promo/en/5-trial.png` and
  `promo/sv/5-trial.png`; both are 1206x2622.
- Added bilingual `support/index.html` on `gh-pages` and in `main`.
- Intended public Support URL:
  `https://marcusisinger.github.io/ekonomi-app/support/` (requires Marcus to push).

## Findings from this broader audit

## Fixes applied in this pass (uncommitted at checkpoint)

- Added in-app Privacy Policy and Support buttons in Settings, presented with `SFSafariViewController` in `App/Sources/SafariView.swift`.
- Changed the debug demo members to fictional Alex/Sam.
- Replaced the automatic first-launch timer with a free StoreKit trial product ID `com.isinger.Riksdaler.pro.trial`; the paywall has a trial button and explains the 7-day duration, feature lockout, and subsequent one-time charge.
- Added the local StoreKit trial product and updated Pro-dependent UI-test launch arguments.
- Corrected and published the hosted privacy policy and added hosted terms of use on `gh-pages`.
- Added first-launch consent for municipality/year API sharing, a Settings toggle for withdrawing or changing consent, and an in-app Terms of Use link.
- Blocked new reference-data API requests unless consent is explicitly allowed; cached data remains available locally.

## Remaining audit findings and decisions

1. **Guideline 5.1.1(i), in-app privacy policy link:** fixed in code with Settings
   links; the hosted privacy policy and terms are pushed on `gh-pages`.
2. **Guideline 3.1.1, trial implementation:** code now uses a free trial IAP and
   receipt purchase dates. ASC still needs the actual Non-Consumable IAP at Price
   Tier 0 named `7-day Trial`; ASC writes require Marcus's confirmation.
3. **Guideline 2.3.9, fictional screenshot data:** seed names are now Alex/Sam;
   existing PNGs have not been overwritten and still need recapture by Marcus.
4. **Guideline 2.4.1, iPad compatibility:** `project.yml` sets
   `TARGETED_DEVICE_FAMILY: "1"` (iPhone only). Apple says iPhone apps should
   run on iPad whenever possible. Decide whether to enable iPad support and
   supply the required iPad screenshots, or document why iPhone-only is
   intentional.
5. **Guideline 5.1.1 privacy details:** review the ASC privacy questionnaire and
   ensure the policy explicitly covers data use, third-party sharing, retention,
   deletion, and how users request deletion. The app has no account/login, so
   the account-deletion rule is not applicable; household deletion exists.
6. **App Store Connect-only checks (read-only audit completed 2026-12-31):**
   ASC confirms app name Riksdaler, FINANCE primary category, no secondary
   category, FOUR_PLUS rating, and the correct privacyPolicyUrl in sv/en-US.
   The trial IAP is absent. Both app-store-version localizations still have
   `supportUrl` set to the GitHub repository and `whatsNew` null. The EULA
   relationship is null. Create the trial IAP at Price Tier 0 named exactly
   `7-day Trial`, update Support URL and what's New, add an EULA/policy
   agreement as appropriate, and verify keywords, review notes, IAP visibility,
   and a sandbox purchase. ASC writes require Marcus's confirmation.
7. **Intellectual-property/legal check:** the repo uses PolyForm Noncommercial
   1.0.0 while the app is sold on the App Store. Have Marcus confirm the
   licensing is intentional; this is a legal review item, not something the
   code audit can prove compliant.
8. **Privacy manifest/consent:** Apple's privacy documentation says data
   processed only on device is not "collected," so the empty manifest collected-
   data array is appropriate; do not add local-only household data. Municipality
   and year are still transmitted to Skatteverket/SCB and are disclosed in the
   hosted policy. Onboarding now requires an explicit allow/decline choice;
   skipping declines consent, and Settings provides an easy way to change it.
   The app still transmits municipality/year after consent, so the ASC privacy
   questionnaire must describe those transmissions and their purposes.

## Verified repository state before this audit pass

- Local `main`: `b0af18d`, build 448/448, clean.
- Mac `main`: `e4afbfa`, build 450/450, clean.
- Local and Mac `gh-pages`: `211e0ae`, clean.
- No GitHub push has been performed by the agent.
