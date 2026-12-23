# SlidingRuler macOS port — investigation

**Status: post-v1.0. Investigated 2026-12-23, not implemented.**

## Current state

`Packages/SlidingRuler` is a vendored package: 35 files, ~3,050 lines.
Every file is wrapped in `#if canImport(UIKit)` and the package declares
iOS 17 only. Consumers:

- `SalaryFeature/SalaryInputView.swift` — salary ruler (package is iOS-only).
- `SkuldfriFeature/LoanEditor.swift` — two ruler wrappers.
- `SkuldfriFeature/LoanListView.swift` — year ruler.

All three SkuldfriFeature sites already have `#if os(iOS)` guards with
Picker fallbacks on macOS.

## What is portable as-is

~32 of the 35 files — styling, cells, scale views, preference keys,
extensions, `Utils`, `Ruler` — use only SwiftUI and CoreGraphics.
They only need the guard widened to
`#if canImport(UIKit) || canImport(AppKit)`.

## Real work (estimate: 1–2 hours)

1. **Drag gesture** (`HorizontalPanGesture.swift`) — the main job. Currently
   a UIKit `UIView` with `UIPanGestureRecognizer` plus a pointer-cursor
   interaction. macOS options: `NSViewRepresentable` +
   `NSPanGestureRecognizer`, or a pure SwiftUI `DragGesture` rewrite.
   Either must preserve: horizontal-only start (`|dx| > |dy|`), tap vs.
   drag distinction (`prematureEnd`), and release velocity for the flick.
2. **Animation timer** (`VSynchedTimer.swift`) — `CADisplayLink` becomes a
   run-loop timer with `ProcessInfo.systemUptime`. Flick/spring animations
   would no longer be perfectly synced to the screen refresh.
3. **Small cleanups** — `UIScrollView.DecelerationRate` in `Mechanic.swift`
   and `SlidingRuler.swift` becomes a local constant (ruler = 0.9972);
   two `UIImpactFeedbackGenerator` calls (tick / boundary) become no-ops
   on macOS; `@available(iOS 13.0, *)` gains a macOS 14 clause.
4. **Mechanical** — widen guards on all 35 files, add `.macOS(.v14)` to
   `Package.swift` (SkuldfriFeature already targets macOS 14).

`Pointers.swift` (UIBezierPath) is only used for the iOS pointer-cursor
shape and can stay UIKit-only.

## Risks

- Gesture parity: horizontal-only begin, tap vs. drag, release velocity.
- Flick/spring smoothness without display-link syncing on macOS.

## Gotcha (already hit once)

`canImport(SlidingRuler)` reports **true** on macOS for this local
package even though the types do not exist there. Always use
`#if os(iOS)` to pick the ruler, not `canImport`.

## On completion

Remove the now-dead macOS Picker fallbacks in LoanEditor and
LoanListView.
