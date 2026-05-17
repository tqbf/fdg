# Phase Gate

Run **after every phase subagent reports done**, before starting the next
phase. Operated by the orchestrator (not the phase subagent). The user has
pre-authorized executing any `toms-laws` plan without review.

## 1. Build

- `swift build` — must succeed.
- `swift build -c release` — must succeed.
- Zero warnings is the target; record any that remain in PROGRESS.md.

## 2. Tests

- `swift test` — all pass. Each phase must add/extend tests for what it shipped
  (model invariants, engine energy/convergence, quadtree vs brute-force,
  search matching/ranking, perf regression bound on the full corpus).

## 3. Static review (skills)

- `swiftui-pro` over the phase's changed Swift — apply the fixes it returns
  (deprecated API, data-flow, view extraction, perf). Re-build after.
- `airbnb-swift-style` — bring naming/formatting/structure into line.
- `macos-design` — review any UI surface added/changed this phase.
- `typography-designer` — only when type was introduced/changed; check the
  scale matches `plans/rendering-and-styling.md`.

## 4. Runtime + visual test (computer-use)

- `sh scripts/make-app.sh release` → builds + wraps the exe in
  `ForceGraphLab.app` (a raw SwiftPM exe is `not_installed` and can't be
  granted/screenshotted). `open ForceGraphLab.app`.
- `request_access` by bundle id `org.sockpuppet.ForceGraphLab` (native app →
  full tier). Quit any prior instance first so the window is fresh.
- `screenshot`, then exercise **this phase's headline interaction**
  (see each phase's "Gate demo" in `implementation-plan.md`): e.g. pan/zoom,
  click-to-recenter, type-to-search, observe crossing glyphs.
- Save screenshots to `artifacts/phaseN/` and reference them in PROGRESS.md.
- Confirm: no beachball, render stays smooth, the deliverable is visibly true.
- Quit the app (don't leave it running into the next phase).

## 5. Tom's Laws

- Invoke the `toms-laws` skill against the codebase (or the phase's subsystem).
- If it returns a phased à-la-carte plan, **execute the beneficial phases now**
  without presenting them (user-authorized). Skip only changes that are purely
  cosmetic churn, destructive, or out of scope for what exists yet — note any
  skipped item and why in PROGRESS.md.
- Re-run Build (1) + Tests (2) after applying changes.

## 6. Record & proceed

- Update `PROGRESS.md`: what shipped, gate results (build/test/visual), skill
  findings applied, Tom's Laws actions taken/deferred, known gaps, and the
  next phase's entry conditions.
- Update `PLAN.md` only if structure/decisions changed.
- Do **not** `git commit` (no commits unless the user asks). Working tree +
  PROGRESS.md is the record.
- Only then start the next phase's subagent. Phases never overlap.

## Fail handling

If build/tests fail or the visual test contradicts the claimed deliverable:
fix in-place (orchestrator or a focused follow-up subagent) until green before
the gate passes. A phase is not "done" until its gate is fully green.
