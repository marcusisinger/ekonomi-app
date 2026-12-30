# AGENTS.md — working notes for AI agents

Riksdaler (public name), bundle id `com.isinger.Riksdaler`. Swedish
household-economy app: Inkomst → Budget → Lån, shared state via
`Packages/EconomyKit`. See `README.md` for the app overview and
`ROADMAP.md` for what is open and what is deferred.

## Where the code lives

All work happens on the Mac, not locally:

- SSH: `ssh -o BatchMode=yes -o ConnectTimeout=15 marcusi@10.0.1.107`
- Repo: `~/git/ekonomi-app`
- Simulator (iPhone): `F7D69D49-70F9-49C0-BAE2-9EC263758767`

## Build and test

- Generate the project with `scripts/generate.sh`, never bare
  `xcodegen generate` — the script stamps `CURRENT_PROJECT_VERSION`
  in `project.yml` from the git commit count, so build numbers
  increase automatically and survive regeneration. (Xcode's own
  increment only edits the generated, gitignored `.xcodeproj`.)
  `MARKETING_VERSION` stays manual.
- iOS app + UI tests:
  `xcodebuild test -scheme Riksdaler -destination "platform=iOS Simulator,id=F7D69D49-70F9-49C0-BAE2-9EC263758767" -derivedDataPath build/DerivedData`
- Package tests (macOS, fast): `cd Packages/<Pkg> && swift test`.
  The generated package schemes (including `SkuldfriFeature`) have
  **no test action** — `xcodebuild test -scheme SkuldfriFeature`
  errors — so package unit tests always go through `swift test`.
  `SkuldfriCore` holds the pure math; keep it decoupled from iOS-only UI.
- Speeding up UI-test iteration: `project.yml` sets
  `COMPILATION_CACHING: YES`. Build once with
  `xcodebuild build-for-testing -scheme Riksdaler -destination ... -derivedDataPath build/DerivedData`,
  then rerun a single test without rebuilding with
  `xcodebuild test-without-building -scheme Riksdaler -only-testing:RiksdalerUITests/<Class>/<method> -destination ... -derivedDataPath build/DerivedData`
  (same destination and DerivedData path as the build).
- UI-test `XCTAttachment` screenshots are **not retained** in the
  xcresult bundle with this setup. For visual verification, install
  the built `.app`, launch it with launch args (below), and use
  `xcrun simctl io <id> screenshot /tmp/shot.png`, then `scp` it back.

## Launch args (DEBUG only, in `RiksdalerApp`)

- `-EkReset` — wipes persisted data (household JSON files in
  Documents + all UserDefaults) before seeding. **UI tests must pass
  it before `-EkSeed`**: launches do not clear the app container, so
  data written by an earlier run (e.g. loan links) persists and
  disables the same loans in the next run.
- `-EkSeed` — fills the store with demo data (members Marcus/Eleni,
  loans, salary 32 000, first kommun).
- `-EkSkipOnboarding` — pre-marks onboarding as seen.
- `-EkTab N` — preselect tab (0=Hem, 1=Inkomst, 2=Budget, 3=Lån, 4=Inställningar).
- `-EkShowPaywall` — present the Pro paywall on launch.
- `-EkPro` — unlock Pro without a purchase (UI tests / screenshots).

To force a mode that has no launch arg (e.g. `incomeMode=parental`),
edit the app container plist while the app is terminated:
`plutil -replace incomeMode -string parental
"$CONTAINER/Library/Preferences/com.isinger.Riksdaler.plist"`
(container path from `xcrun simctl get_app_container <id> com.isinger.Riksdaler data`).

## Gotchas

- **Never test platform availability with `canImport(SlidingRuler)`.**
  It reports true on macOS for this local package even though the
  types do not exist there. Use `#if os(iOS)`.
- `SlidingRuler` is iOS-only (`#if canImport(UIKit)` everywhere).
  macOS port is deferred to post-v1.0 — see
  `docs/ruler-macos-port-2026-12-23.md`. Do not start it before v1.0.
- Wording: **Skuldfri → Lån**, **F-kassan → föräldrapenning** in all
  user-facing strings. UI is bilingual (Swedish / English) via
  `EconomyLocale.isSwedish`.
- The Income tab uses a large navigation title, matching the other tabs.
  Keep the fetched-status inset background on the inner caption/control so
  it does not paint over the large-title slot.
- PlanningCalendar drag-painting is behind an off-by-default
  "Måla/Paint" toggle — it must stay off by default, or painting
  fires when scrolling.

## Testing rules (learned the hard way — keep tests boring)

- **Tests must not depend on the host environment.** No assumption
  about the Mac's locale, language, or defaults. If a test changes a
  setting, set the opposite value first so the change is real
  (e.g. `setLanguage` test sets English before Swedish). UI lookups
  accept both Swedish and English strings — the simulator locale is
  English.
- **UI tests reset state first.** Always launch with `-EkReset`
  before `-EkSeed`. Launches do not clear the app container, so data
  from an earlier run (loan links, categories) leaks into the next.
- **Re-query UI elements; never reuse a bound element.** Elements
  grabbed once from `allElementsBoundByIndex` go stale while sheets
  animate in, and taps on stale frames are silent no-ops. Re-query a
  fresh element per candidate, wait for `isHittable` — `exists` is
  not enough (zero-sized glass-toolbar frames report as existing).
- **Wait on conditions, not sleeps.** `waitForExistence` /
  `isHittable` / sheet-dismissed checks beat `Thread.sleep`. SwiftUI
  `Menu` items surface as `buttons`, not `menuItems`, in the
  accessibility hierarchy — search both, with a `label CONTAINS[c]`
  predicate fallback.
- **Decide the error contract before writing tests.** Clamping vs
  throwing is a design decision, not an implementation detail. Tests
  assert the contract; when the contract changes, update the tests
  in the same commit.
- **Qualify feature types in tests.** Bare `[Category]` is ambiguous
  — XCTest exports its own `Category`. Use `[BudgetFeature.Category]`
  and the same pattern elsewhere.
- **Pure math goes in unit tests; UI tests are crash probes only.**
  Keep `SkuldfriCore`/`BudgetMath`/`EconomyKit` logic testable without
  a simulator. UI tests exist to prove the app survives the scary
  interactions, not to assert exact values.
- **One history, one place.** Commit from one machine only; `git
  fetch` and reconcile before starting new work. The same fix
  committed twice (Mac + local) made the merge noisy even though
  both sides were right.

## Conventions

- Commit on `main` directly; conventional, descriptive messages.
  One concern per commit.
- `docs/` holds dated investigation/review notes; add a new dated
  file rather than editing old ones.
- Do not touch live homelab services from this repo. Simulator and
  Mac build only.
