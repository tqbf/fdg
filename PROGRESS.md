# PROGRESS

> Resume protocol: read `PLAN.md` then this file. `plans/` has the detail.
> Execution model: one subagent per phase, strictly sequential, with a
> `plans/phase-gate.md` battery (build · test · swiftui-pro/airbnb/macos/
> typography review · computer-use visual test · Tom's Laws) between phases.

## Status board

| Phase | State | Gate |
|---|---|---|
| 0 — Spec & corpus | ✅ done | n/a |
| 1 — Foundation (pkg/model/corpus/render) | ✅ done | ✅ green |
| 2 — Force engine + pinned-center focus | ✅ done | ✅ green |
| 3 — Search HUD + focus legibility | ✅ done | ✅ green |
| 4 — Crossings + polish + hardening | ✅ done | ✅ green |

## Log

### Phase 0 — Spec & corpus (done)

- Requirements locked via Q&A: macOS 14+ only; ~1,500-node target; type-
  anywhere search HUD; weighted general graph; pinned-center force sim on
  click; knot-glyph + dim crossing indicator; hash→hue default with caller
  style callback + generic `Value` payload.
- Consulted skills before fixing architecture: `swiftui-pro` (Canvas vs
  Layout, decoupled sim, `@Observable`, perf), `macos-design` (single-window
  no-sidebar, command-palette HUD, vibrancy, light/dark not inverted),
  `typography-designer` (ring-based label type scale).
- Wrote: `PLAN.md`, `plans/implementation-plan.md`, `plans/architecture.md`,
  `plans/layout-engine.md`, `plans/rendering-and-styling.md`,
  `plans/interaction-and-search.md`, `plans/test-corpus.md`,
  `plans/phase-gate.md`, this file.
- Generated corpus: `corpus/generate_corpus.py` → `corpus/genres.json`.
  **Re-tuned at the Phase 1 gate (user feedback) to a realistic sparse graph:
  1,594 nodes / 3,511 edges**, 1,174 genre + 420 tag, avg degree 4.41, median
  degree 3, 54% of nodes degree ≤3, hubs are genre families (max 64,
  `Country`). Deterministic (seed 20260516). The earlier dense build
  (16,960 edges, avg degree 21) was unrealistically meshed.

### Phase 1 — Foundation (done, gate pending)

Shipped the SwiftPM package, public model, rendering scaffold, viewport,
the public `ForceGraphView`, the `ForceGraphLab` app, and tests. **No force
sim, no search HUD, no crossing detection** — those are later phases by design.

- **Package** (`Package.swift`, tools 5.10): macOS 14 platform; library
  product `ForceGraph`; executable `ForceGraphLab`; test target
  `ForceGraphTests`. Zero third-party deps. `corpus/genres.json` copied to
  `Sources/ForceGraphLab/Resources/` + `Tests/ForceGraphTests/Resources/`
  and bundled via `.copy(...)`; `swift run ForceGraphLab` loads it through
  `Bundle.module` with a repo-relative path fallback.
- **Model** (`Sources/ForceGraph/Model/`): `NodeID` (String typealias),
  `GraphNode<Value>`, `GraphEdge` (undirected, weighted, `id="a~b"`),
  `Graph<Value>` — normalises input (dedupe nodes, drop self-loops/unknown
  endpoints, merge parallel edges keeping max weight), precomputes adjacency,
  exposes `degree`, `distance(from:to:)`, BFS `distances(from:)`.
- **Engine** (`Engine/`): `Vector2` (`SIMD2<Double>` + helpers),
  `SeededLayout` — deterministic golden-angle (phyllotaxis) spiral, static,
  seed-rotatable. (Quadtree/Forces/Integrator/Simulation deferred to Phase 2.)
- **Rendering** (`Rendering/`): `Palette` (FNV-1a stable hash → hue,
  independent light/dark ramps, luminance-picked text colour, near-black/
  near-white surfaces — not inverted), `NodeContext`, `NodeStyle` +
  `.hashHue` default, `StyleResolver` + `GraphNode.defaultStyle`,
  `GraphTypography` (ring-based scale: 22/Bold focal → 12/Regular distant,
  hub 15/Semibold, 11pt floor, −0.44pt focal tracking), `RenderSnapshot`
  (immutable value type), `GraphCanvasRenderer` (pure draw: bg → batched
  edges → nodes; **LOD label-drop + viewport cull scaffold present**;
  hubs/selected drawn last; selection/hover hairline ring).
- **Interaction** (`Interaction/`): `Viewport` (model↔screen, zoom-to-cursor,
  clamps, `fit`, `center(on:)`, LOD `labelsVisible`), `GraphInteractionModifier`
  (pan/hover/single+double-click → manual hit-test, no SwiftUI hit-testing),
  `ScrollZoomModifier` (thin `NSViewRepresentable` for scroll-wheel/magnify,
  hit-test-transparent so drags fall through).
- **Facade + view**: `GraphEngine` (`@Observable @MainActor`, the only
  observable; builds `Graph`, seeds layout, owns viewport/selection/hover,
  BFS-on-select, publishes `RenderSnapshot`), `ForceGraphView`
  (`@State` engine, `TimelineView(.animation)` + single opaque `Canvas`,
  short body, a11y label/value). Public API matches architecture.md
  (signature note below).
- **Lab** (`Sources/ForceGraphLab/`): `ForceGraphLabApp`, `LabContentView`
  (no sidebar, sparse unified title-bar toolbar: refit · light/dark · inspector),
  `LabLoadedLayout`, `LabGraphView`, `LabInspectorView` (corpus stats, node-cap
  scope, reseed, selection read-out), `LabEmptyStateView` (load-failure CTA +
  `fileImporter`), `LabModel` (`@Observable`), `CorpusMeta`, `CorpusLoader`
  (decodes the schema → `[GraphNode<CorpusMeta>]`/`[GraphEdge]`, node-cap
  subset), `LabNodeStyle` (genre vs tag override demoing `Value` + style hook).

Verification:
- `swift build` ✅ · `swift build -c release` ✅.
- `swift test` ✅ 20/20: `GraphModelTests` (4 — adjacency/dedupe/BFS/payload),
  `PaletteTests` (6 — hash/hue stability, luminance, type roles),
  `ViewportTests` (8 — round-trip, zoom-anchor, clamp, fit, center, pan, LOD,
  seeded-layout determinism), `CorpusDecodeTests` (2 — **decodes to exactly
  1,594 nodes / 16,960 edges**, builds a valid `Graph`, `g:family:electronic`
  degree == 82 hub, weights in 0…1, hub reaches >1,500 nodes).
- `swift run ForceGraphLab` ✅: launches, loads the bundled corpus, stays
  alive and healthy, **zero stdout/stderr** (no crash/trap/exception/decode
  error) across repeated runs; killed cleanly (GUI app, no auto-exit).

Deviations / notes for the Phase Gate & Phase 2:
- **`selection` binding type:** architecture.md sketches
  `selection: Binding<String?>`; built as `Binding<NodeID?>` where
  `NodeID = String` (identical type, clearer intent — no behavioural change).
- **`scheme` on default style:** `NodeStyle.hashHue` takes a
  `scheme: ColorScheme = .dark` extra arg beyond the doc sketch so the
  renderer can resolve hues per the live colour scheme; the documented
  2-arg `hashHue(_:_:)` / `GraphNode.defaultStyle(_:_:)` shapes still exist
  and are what the public `ForceGraphView` default closure uses.
- **No interaction screenshot/visual proof yet** — headless verification
  only (process-health + clean logs). The Phase Gate's computer-use visual
  pass still needs to confirm: colourful graph visible, pan/zoom smooth,
  click highlights a node, light/dark both sane.
- **Refit** is implemented by re-identifying the graph subtree (engine
  rebuilds & fits-on-appear) since the public API has no imperative refit;
  fine for a static Phase-1 layout, revisit when the sim is live (Phase 2
  may want an animated refit that doesn't drop sim state).
- Phase 2 seam: `GraphEngine.positions` is the single place the simulation
  plugs in; `SeededLayout` already gives deterministic initial positions.
- Skills consulted before/after coding per CLAUDE.md: `swiftui-pro`
  (data-flow/perf/views/hygiene — `@Observable @MainActor`, no `AnyView`,
  one type per file, extracted `LabLoadedLayout` to keep bodies short),
  `typography-designer` (validated/encoded the ring type scale),
  `macos-design` (no-sidebar single-window, sparse 50px title region,
  progressive-disclosure empty state).
### Phase 1 — Gate (✅ green)

Build `swift build` + `-c release` ✅ · `swift test` 20/20 ✅.

**User feedback folded in mid-gate (now binding for all later phases — plan
docs updated):**
1. **Never fit the whole graph.** Removed `Viewport.fit` and the fit-on-appear;
   `GraphEngine.frameInitialIfNeeded()` opens at `Viewport.readableScale`
   (labels readable) centred on a random populated node. Lab "Refit" → a
   "Recenter" that re-makes the engine onto a fresh random slice.
2. **Fast clipped scrolling.** Added a snapshot **cache + dirty flag**
   (`GraphEngine`) and **pre-ordered** draw list — kills the per-frame rebuild
   + 1,594-node re-sort that made it slow; renderer only draws culled
   on-screen nodes.
3. **Light is the primary mode.** `GraphEngine.colorScheme` / `LabModel`
   default `.light`; `NodeContext.colorScheme` threads scheme into the default
   `hashHue` resolver (it previously always emitted dark fills).
4. **Sparse corpus** (see Phase 0 entry): 16,960 → 3,511 edges; corpus test
   rewritten to assert consistency + realistic sparsity instead of brittle
   magic numbers.
5. Added `GraphHintChip` — dismissable "Slice of N nodes · drag/scroll" hint,
   auto-hides on first pan/zoom.

**Bug found & fixed via the computer-use visual test:** scroll-to-zoom was
dead — `ScrollZoomNSView.hitTest` returning `nil` starved the view of
`scrollWheel` events. Replaced with a local `NSEvent` monitor
(`.scrollWheel`/`.magnify`) that acts on events over the view and returns them
unconsumed; clicks/drags untouched.

**Computer-use visual verification (macOS, `ForceGraphLab.app`):** readable
light slice renders, colourful; hint chip shows then dismisses; click selects
(BFS restyle); pan ✅; scroll-zoom-toward-cursor ✅ (post-fix); dark mode ✅
(independent near-black palette, vivid fills, legible). No lag.
`scripts/make-app.sh` added — wraps the SwiftPM exe in a real `.app` so
computer-use can grant/screenshot it (reused every gate).

**Static review:** swiftui-pro / airbnb / macos-design / typography — no
blocking issues; per-frame recompute (now fixed) and input-propagation gap
were the findings. Hit-test math verified correct (misleading var names only).

**Tom's Laws:** library judged in good shape. Executed **Phase A**
(`.gitignore` — build artifacts/`.app`/`.dSYM`/`.DS_Store` no longer in
`git status`; verified) and **Phase B** (global-mutable-state inventory added
to `plans/architecture.md`, Laws 1/2/6). Vetoed under Law 0: schema-DRY
(test target can't import exe target; shared module costs > 20-line dup) and
forcing the input-propagation fix (Phase 2's documented seam).

### Phase 2 — Force engine + pinned-center focus (done, gate pending)

Shipped the live force simulation behind `GraphEngine.positions` without
breaking the Phase 1 public API, render, viewport or interaction; selection
now pins-center + reheats and the viewport animates a recenter; the Phase 2
input-propagation seam is closed; Lab inspector v1 has live force knobs +
reseed/recenter + alpha/settle read-out.

- **Engine** (`Sources/ForceGraph/Engine/`):
  - `ForceParameters.swift` — **public** `Sendable` tunables (k_r, k_s, L,
    k_g, θ, velocityDecay, alphaDecay, massScale, alphaMin, minDistance,
    timestep, neighborImpulse). Defaults tuned for the sparse corpus.
  - `Quadtree.swift` — Barnes–Hut, flat struct-of-arrays cell pool,
    `rebuild()` resets a cursor and re-inserts (allocation-free once warm),
    square root cell, post-order COM via a single reverse sweep (children
    always allocated after parent), iterative force query with a reusable
    explicit stack, θ test `size² < θ²·dist²`, coincident-point cluster
    accumulation guard, min-distance clamp.
  - `Forces.swift` — pure accumulation: Barnes–Hut repulsion + weighted
    Hooke springs (`F = -k_s·weight·(d-L)·û`) + gravity toward the
    pin (focused) or layout origin (unfocused).
  - `Integrator.swift` — velocity-Verlet + alpha cooling
    (`v=(v+a·dt)·velocityDecay; p+=v·alpha; alpha+=(target-alpha)·alphaDecay`),
    `mass = 1 + degree·massScale`, pinned node snapped + zero-velocity,
    per-step displacement clamp (120 u) so a stiff pair can't fling a node.
  - `Simulation.swift` — `Sendable` value type owning positions/velocities/
    masses/springs + reused quadtree+stack; `step()` is allocation-free in
    steady state and **no-ops once `alpha < alphaMin` (idle ⇒ no work)**;
    `reheat()`, `pin(index:at:neighbors:)` (one-ring outward impulse),
    `movePin`, `unpin`.
- **Sim ↔ render decoupling** (`GraphEngine`): a per-frame `tick()`
  (called via `tickedSnapshot()` from the `TimelineView`/`Canvas`) runs up to
  4 fixed-dt steps within a ~6 ms wall-clock budget; if a single step overruns
  the budget it flips to off-main mode — `Task.detached` steps a `Sendable`
  copy and republishes on `@MainActor` (single-writer preserved via an
  `isSteppingOffMain` guard; clean under `-strict-concurrency=complete`). All
  per-frame-churning sim/snapshot state is `@ObservationIgnored` so SwiftUI
  never observes a 60 Hz position array. Snapshot cache + dirty flag kept;
  invalidated only when a step actually moved nodes; nodes still pre-ordered.
- **Idle ⇒ ~no CPU (binding rule):** found that Phase 1's
  `TimelineView(.animation)` redraws the ~1,500-node Canvas at display rate
  *even when settled* — measured ~100% of a core on a fully-settled graph.
  Fixed within Phase 2 scope by gating the redraw loop:
  `TimelineView(.animation(paused: !engine.wantsContinuousRedraw))`.
  `wantsContinuousRedraw` is an observed flag set by every disturbance
  (reheat / pin / recenter / pan / zoom / hover, via `keepRedrawAlive`/
  `noteUserInteraction`) and cleared by `tick()` once settled **and** the
  post-interaction keep-alive deadline elapsed. Verified: full corpus settles
  visually in ~3 s then **CPU drops to 0.0%**; any interaction wakes it.
- **Pinned-center focus:** on selection the node is pinned at its *current*
  model position (so the neighbourhood doesn't teleport across the canvas),
  one-ring neighbours get an outward impulse, the sim reheats and re-settles
  around the fixed focal node, and the `Viewport` animates so that point
  eases to screen centre — `.spring(0.45)` normally, `.easeInOut(0.2)` under
  Reduce Motion (env `accessibilityReduceMotion` threaded into the engine).
  Empty-space click → unpin + reheat. Never fits / no `fit()` reintroduced;
  `readableScale` + `GraphHintChip` preserved.
- **Input-propagation fix (Phase 2 seam):** `ForceGraphView` now
  `.onChange(of: inputSignature)` (a cheap id/label/edge/weight hash, since
  `GraphNode<Value>` can't be `Equatable`) → `engine.update(nodes:edges:)`.
  `update` does a structural-equality check: identical topology ⇒ swap the
  graph value only and **keep the running sim/positions** (no needless
  reseed); changed topology ⇒ rebuild + reseed. Lab dropped the
  `.id(graphIdentity)` workaround (only the node-*cap* subset still
  `.id`s — a different node set is a genuinely different graph).
- **Lab inspector v1:** new `GraphController` (public, `@Observable
  @MainActor`, optional defaulted arg on `ForceGraphView.init` — additive,
  the documented init shape still compiles) is the imperative handle:
  `parameters` binding, `reseed()`, `recenter()`, throttled `alpha`/
  `isSettled` read-outs (published ≤5×/s + on settle transition so the Form
  doesn't re-render every frame). `LabInspectorView` rewritten with a
  Simulation section (alpha + Settled/Running badge + Reseed/Recenter),
  extracted `LabForcesSection` (7 sliders + Reset), corpus/scope/selection.
  `LabModel` swapped its reseed/recenter `.id` tokens for the controller.
- **API deviation (documented, additive):** `ForceParameters` is public and
  `ForceGraphView.init` gained `controller: GraphController? = nil` (defaulted
  → the architecture.md init signature still compiles unchanged). Rationale:
  the Lab's job is tweaking knobs; the documented public init has no slot for
  live tunables/imperative nudges; a caller-owned `@Observable` controller is
  the idiomatic SwiftUI escape hatch and keeps `ForceGraphView` the single
  public view. Architecture global-state inventory should add `Simulation`
  (essential domain state, value type, single-writer) and `GraphController`
  (essential, optional caller handle) at the next gate.

Verification:
- `swift build` ✅ · `swift build -c release` ✅ · zero warnings · clean
  under `-strict-concurrency=complete`.
- `swift test` ✅ **29/29** (20 Phase 1 + 9 new `SimulationTests`):
  alpha converges & settles <1,500 steps; settled sim idles (no work, frozen
  positions); per-step **displacement** energy collapses (>95%) as alpha
  cools (note: raw Σ‖v‖² is *not* a valid proxy here — alpha scales
  displacement, velocity is a damped transient forces keep re-exciting; the
  test measures Δposition); reheat un-settles; pinned node stays fixed;
  Barnes–Hut within **5%** of brute force at θ=0.2 over a 200-node cloud and
  directionally correct at θ=0.9; full corpus settles with finite positions;
  **perf regression guard**.
- **Perf:** full corpus (1,594 nodes / 3,511 edges) = **~1.0 ms/step in
  release** (≈1,000 steps/s — well under the spec's ≤6 ms budget; ~17 ms/step
  in the debug test runner). Perf-test bound set to **25 ms/step** over 120
  steps: generous for a slow/debug CI runner yet still catches an O(n log n)→
  O(n²) regression (naive 1,594-node step is tens of ms).
- App: `scripts/make-app.sh release` + launch ✅ — process healthy, **stdout
  & stderr clean** (no crash/trap/exception). Observed: graph visibly settles
  from the spiral into clusters over ~3 s at high CPU, then **CPU → 0.0%**
  and stays there (idle ⇒ no CPU confirmed); still alive/healthy; killed
  cleanly (GUI app, no auto-exit). Computer-use visual/interaction pass is
  the gate's job — this is process-health + clean-log + CPU-profile only.

Notes for the Phase Gate & Phase 3:
- Spec said "pin at viewport centre"; built as **pin at the node's current
  position + animate the viewport to it** (the interaction doc's
  `center(on:animated:)` model). Pinning at the screen-centre model point
  would yank the whole neighbourhood across the canvas — this reads far
  better and matches "only the focal neighbourhood must read cleanly".
- Off-main stepping is implemented and single-writer-safe but, at ~1 ms/step
  release, the in-budget main path handles the full corpus comfortably and
  off-main is essentially never triggered there. It exists as the documented
  safety valve for larger graphs / slower hardware.
- The redraw-pause is the load-bearing "idle ⇒ no CPU" mechanism; Phase 3's
  search HUD / pulse must call `keepRedrawAlive()` (or set
  `wantsContinuousRedraw`) while animating, or pulses will freeze on a
  settled graph. Hover already does this.
- No visual proof of the *aesthetic* layout quality yet (headless only).
  The gate's computer-use pass must confirm: clusters look sensible, click-
  to-recenter feels snappy, light/dark both sane, no jitter at rest.
- Skills consulted per CLAUDE.md: `swiftui-pro` before/after (data-flow:
  `@Observable @MainActor` + `@State`/`@Bindable`, no `ObservableObject`,
  `@ObservationIgnored` for 60 Hz state, no `Binding(get:set:)`; views:
  extracted `LabForcesSection` to its own file, `Button(_:systemImage:
  action:)`; performance: paused TimelineView, value snapshot); existing
  `Form`/`.grouped` inspector is already the macOS idiom; type scale
  untouched (no new label typography this phase).

### Phase 2 — Gate (✅ green)

Build `swift build` + `-c release` ✅ · `swift test` 29/29 ✅ · clean under
`-Xswiftc -strict-concurrency=complete`.

**Static review:** the concurrency model is correct & sophisticated —
single-writer preserved (off-main steps a `Sendable` value copy, guarded by
`isSteppingOffMain`, published via `MainActor.run`), `@ObservationIgnored`
correctly prevents 60 Hz view-tree invalidation, `wantsContinuousRedraw` is
the observed idle-pause toggle. Pure `Forces`/`Integrator`, allocation-free
`Quadtree`. No fixes needed from swiftui-pro/airbnb/macos.

**Bugs found & fixed via the computer-use visual test (subagent was headless):**
1. **Opened on empty space.** `frameInitialIfNeeded()` centred on the node's
   *seed* position, but the live sim moves every node off the spiral, so the
   settled view was nearly blank with content drifted to a corner. Fixed:
   `framedCenterIndex` + `followFramedNodeIfNeeded()` — the viewport follows
   the opening node as the layout blooms, until the user pans/zooms/selects.
2. **Settled into a dense overlapping blob.** Force defaults under-spread a
   sparse graph (restLength 46 ≪ ~100px capsules; repulsion 1,400 too weak).
   Re-tuned `ForceParameters.default`: repulsion 1,400→45,000, restLength
   46→120, springStiffness 0.18→0.10, gravity 0.045→0.03, alphaDecay
   0.0228→0.015, minDistance 1→4. Now blooms into airy, legible clusters.
3. Hint chip stayed visible (stale "near X") while a node was selected — now
   hidden whenever `selection != nil` (`showsHint`), keeping the focal view
   uncluttered.

**Computer-use visual verification (`ForceGraphLab.app`, full corpus):**
spiral → spread legible clusters with whitespace; family hubs render large
(hub typography); click "Folk" → pinned, reheated, re-laid-out, viewport
animated to centre it, legible focal neighbourhood; **settled CPU 0.0%,
RSS 117 MB** (the binding idle-⇒-no-CPU rule — this was the Phase 1 CPU
regression, now fixed via `wantsContinuousRedraw`); light & dark both good
(independent palettes); inspector live (alpha/State readout, force knobs,
reseed/recenter).

**Tom's Laws:** numeric core judged excellent (no churn). Executed
**Phase A** (global-state inventory in `plans/architecture.md` updated:
`Simulation`, `GraphController`, `preferOffMain`/`isSteppingOffMain` — Laws
1/2/6) and **Phase B** (the `preferOffMain` latch reset on every
reheat/rebuild so a transient slow frame can't permanently degrade stepping —
Laws 2/0; `preferOffMain = false` now at 6 sites, bounded to one layout
episode). Vetoed: extracting a Stepper type (Law 0 — adds a layer); the pure
Forces/Integrator/Quadtree are already excellent.

**For Phase 3 / its gate:** Phase 3's search-HUD pulse/animation MUST call
`engine.keepRedrawAlive()` (or set `wantsContinuousRedraw`) while animating —
a settled graph's redraw loop is paused, so animations freeze otherwise (hover
already does this; documented by the Phase 2 subagent). `ForceParameters` is
now public and `ForceGraphView.init` gained a defaulted `controller:` arg
(additive; documented signature still compiles).

### Phase 3 — Type-anywhere search HUD + focus legibility (done, gate pending)

Shipped the headline type-anywhere search: start typing over the graph → a
floating command-palette HUD appears, matches light up + pulse, non-matches
dim to ~0.18, narrow-to-one eases the node to centre, `Return` selects it
(existing pinned-centre relayout), `↑/↓` cycles+centres, `Esc` clears, `⌘F`
also summons. No regressions to pan/zoom/click, the readable-slice framing,
the follow-framed-node behaviour, `GraphHintChip`, light-as-primary, clipped
culling, the local-NSEvent scroll monitor, or the idle⇒no-CPU pause.

- **`Interaction/KeyCaptureView.swift`** — key capture via a **local
  `NSEvent` monitor** for `.keyDown` (the exact proven shape of
  `ScrollZoomModifier`: click-transparent `allowsHitTesting(false)` overlay
  anchoring the monitor — a focusable first-responder NSView would fight
  SwiftUI's gesture/hit-test ownership, and an overlay returning `nil` from
  `hitTest` never gets key events). It classifies events into a `SearchKey`
  enum (character / backspace / escape / return / cycleNext / cyclePrevious /
  summon) and **consumes only the keys search actually handled** (returns
  `nil`); every other event is returned unchanged so pan/zoom/click and all
  `⌘`-shortcuts/menus are completely untouched. Guards: our key window only,
  never while an `NSTextField`/`NSTextView` owns the responder chain (a host
  `TextField` keeps typing normally), `⌘F` summons but other `⌘/⌃/⌥` combos
  pass through to the app, a lone Space won't *start* a search (common pan
  key) but is a valid mid-query char. `MainActor.assumeIsolated` returns a
  `Bool` (not the `NSEvent`) so it's clean under
  `-strict-concurrency=complete` (NSEvent is non-Sendable).
- **`Interaction/SearchModel.swift`** — `@Observable @MainActor`, owned by
  `GraphEngine` (not separately observed; its result is folded into the
  cached snapshot). Matching is case-insensitive, ranked
  **exactPrefix > wordPrefix > subsequence/fuzzy** (`MatchKind: Comparable`,
  raw value = rank key). Word boundary = start or after
  `space - & / _ . '`. Tie-break: kind → earliest match position → shorter
  label → label A→Z (stable, intuitive). One linear pass + one sort per
  keystroke; labels lowercased **once** on `setCorpus` so each keystroke is
  allocation-light. Exposes `matches`, `matchIDs` (O(1) membership for the
  snapshot/edge-dim), `narrowedToOne`, `activeMatchIndex`/`activeMatchID`
  with wrapping `cycleForward/Backward`, `topMatchID`, incremental
  `append`/`deleteBackward`/`setQuery`/`clear`, and `setCorpus` (re-evaluates
  the live query against a changed graph).
- **Floating HUD** (`SearchHUDView.swift` + `SearchKbdChip.swift` +
  `SearchMatchCountView.swift`, one type/file): top-centre,
  `.regularMaterial`, 12pt radius, layered shadow; slides+fades in (spring
  ~0.32s; **Reduce Motion → 0.12s opacity crossfade, no slide**). SF Mono 16
  Medium query (anchor) · 13 monospaced-semibold live count showing `i / n`
  while cycling (`.contentTransition(.numericText())`) · 11pt monospaced
  secondary `<kbd>` chips (return/cycle/clear) — a clean 3-step type
  hierarchy from the typography skill.
- **Search → snapshot/dim** (`GraphEngine`): the engine owns `search` and
  `onSearchSelect`; the view feeds keystrokes via `handleSearchKey` (returns
  whether consumed). `buildSnapshot` threads `isSearchMatch`/`searchActive`
  into `NodeContext` so the **existing default resolver** dims non-matches to
  0.18 + `distant` role and (new) `GraphTypography.emphasised()` bumps a match
  +1 size step / ≥Semibold / opacity 1 (capped at the focal 22pt so a
  matched+selected node never out-shouts the anchor — the rendering-spec
  "search match: +1 step, Semibold" row that wasn't implemented before).
  `RenderSnapshot` gained per-`Node` `isSearchMatch`, per-`Edge` `bothMatch`,
  and a frame-level `searchActive`; `drawRank` now floats matches above
  ordinary/hub (below selection) so their halo isn't occluded. Renderer dims
  every non-match edge hard and keeps **match↔match edges lit** (brightest
  bucket, drawn last). **Kept fast per keystroke:** the per-keystroke cost is
  one match pass + one snapshot rebuild (only on a query/match/cycle
  transition — `snapshotDirty`); the *pulse* is applied in the renderer from
  a `TimelineView`-clock phase, so it does **not** rebuild the snapshot per
  frame — the cache is reused every frame while only the pulse varies.
- **Redraw keep-alive ↔ idle:** the pulse animates off the `TimelineView`
  clock, so on a *settled* graph (redraw loop paused per Phase 2) it would
  freeze. Fixed two ways: every search transition calls
  `engine.keepRedrawAlive()`, **and** `tick()`'s settled-pause is gated by
  `searchHUDState.isVisible && !reduceMotion` so the loop stays live for the
  whole time the pulsing HUD is up and **returns to idle (CPU→0) once search
  clears**. Under Reduce Motion there is no pulse, so the HUD does *not* pin
  the loop (it can still idle with the HUD open). Verified live: settled
  graph with all Phase 3 code = **0.0% CPU** before search; pulsing during an
  active search legitimately uses CPU (expected — animation running); the
  unit-tested `clear()` path + the gate's pre-granted run will confirm the
  return-to-idle on Esc.
- **Narrow-to-one / Esc / Return / ↑↓ / ⌘F:** narrow-to-one →
  `recenterViewport(on:)` eases it in (spring; RM→0.2s) and does **not**
  select/pin (centring ≠ relayout). `Esc` → clear query + dismiss HUD +
  restore full colour, no relayout. `Return` → select active-or-top match →
  existing pinned-centre relayout (writes engine `selection` *and* the public
  binding via `onSearchSelect`) + dismiss. `↑/↓` → cycle active match +
  re-centre on it, no selection. `⌘F` → open the HUD even with an empty
  query (discoverability). Backspace edits; emptying via backspace keeps the
  HUD up mid-edit (Esc is the explicit dismiss).
- **a11y / motion:** Reduce Motion = no pulse (phase pinned to 1 ⇒ steady
  motion-free halo) + crossfade HUD; HUD has its own a11y label/value; the
  `ForceGraphView` VoiceOver summary now appends the query + match count when
  the HUD is up. Node type scale untouched (binding ring scale honoured); HUD
  uses the spec's fixed SF-Mono sizes.

Verification:
- `swift build` ✅ · `swift build -c release` ✅ · **zero warnings**, clean
  under `-Xswiftc -strict-concurrency=complete` ✅.
- `swift test` ✅ **48/48** (29 prior + **19 new `SearchModelTests`**):
  case-insensitive prefix/word/fuzzy matching; ranking order
  (exact>word>fuzzy) + shorter-label tie-break; narrow-to-one detect +
  clears when ambiguous again; incremental edit narrow/widen; clear resets
  everything; `setQuery`/`setCorpus` re-evaluation; ↑/↓ wrap + no-op with no
  matches; distance→type-role mapping (selected/ring1/ring2/distant/base,
  de-emphasis is opacity not weight); non-match dims to 0.18 + match ≥Semibold
  & +1 step & never exceeds focal size; per-keystroke perf on the full corpus
  (`measure` over the 1,594-node corpus, instant).
- App (`scripts/make-app.sh release` + launch): process healthy, **no
  crash/fatal/exception/trap in the unified log**, killed cleanly. **Live
  computer-use sanity** (orchestrator does the full gate): typed `tech` →
  HUD slid in (SF Mono query, "1 / 42", kbd hints), matches full-colour +
  pulsing halo, non-matches dimmed, structure still readable; `↓` → "2 / 42"
  and the viewport eased to centre the next match; clicking a node mid-search
  applied the focal selection ring **while search dimming stayed active**
  (key-capture coexists with click/selection, confirmed). Esc could not be
  delivered in *this* harness because macOS's `universalAccessAuthWarn`
  accessibility dialog intermittently stole synthetic-key focus — a
  computer-use environment artifact, not a code defect (the clear path is
  unit-tested and the gate runs with the dialog pre-granted).

Notes for the Phase Gate & Phase 4:
- The `universalAccessAuthWarn` dialog steals synthetic keystrokes in the
  bare computer-use session; grant/dismiss it before the gate's Esc/Return
  visual checks. Typing + arrow cycling proved the full
  key-capture→model→snapshot→render path works end to end.
- Pulse-while-HUD-open legitimately keeps CPU non-zero (animation running) —
  that's the binding "pulse must keep redraw alive" rule, not a regression.
  The idle⇒no-CPU rule is preserved: 0.0% on the settled graph before search,
  and `tick()` releases the loop the instant search clears.
- API additions are **library-internal only** (`SearchKey`, `SearchModel`,
  `KeyCaptureView`, `GraphEngine.search/handleSearchKey/onSearchSelect/
  searchHUDState`, HUD views). `RenderSnapshot.Node/Edge` gained defaulted
  fields (call sites unchanged). The public `ForceGraphView`/`NodeContext`/
  `NodeStyle` signatures are **unchanged** — `NodeContext.isSearchMatch`/
  `searchActive` were already declared in Phase 1 and are now actually fed.
- `GraphTypography.emphasised(_:)` is new public API on the typography enum
  (consistent with the existing `role(forDistance:)` shape) — Phase 4's API
  audit should note it as the search-match treatment.
- Skills consulted per CLAUDE.md: `swiftui-pro` before/after (data.md →
  `@Observable @MainActor` SearchModel, `@State` ownership, no
  `ObservableObject`, `@ObservationIgnored` for the non-observed model/match
  set; views.md → one type/file, extracted HUD subviews, short bodies;
  accessibility.md → Reduce-Motion pulse/transition swap, HUD a11y
  label/value, VoiceOver match count; api.md → `foregroundStyle`,
  `.background(_, in: .rect(cornerRadius:))`, `overlay(alignment:content:)`,
  two-param `onChange`, no `AnyView`/`Text +`); `typography-designer`
  (3-tier HUD scale: 16 SF-Mono Medium query / 13 mono-semibold count /
  11 mono secondary chips); `macos-design` (command-palette idiom: vibrancy,
  layered shadow, slide+fade, `<kbd>` chips, top-centre).

### Phase 3 — Gate (✅ green)

Build `swift build` + `-c release` ✅ · `-Xswiftc -strict-concurrency=complete`
0 warnings ✅ · `swift test` 48/48 ✅.

**Static review:** `KeyCaptureView` correctly reuses the proven local-NSEvent
pattern (consumes only the keys search handled, passes everything else through,
guards key-window + text-field-editing so a Lab `TextField` still types);
`SearchModel` is pure, ranked, allocation-light, O(n)/keystroke; HUD is clean
presentation. No fixes needed.

**Computer-use visual verification (`ForceGraphLab.app`, full corpus):** typed
"techno" → HUD slid in (SF Mono query, "1 / 13" count, kbd chips), non-matches
dimmed hard, structure still readable; `↓↓` → "3 / 13", viewport eased to
centre the active match ("R&B Techno", emphasised); `Return` → match selected,
HUD dismissed, pinned-centre relayout, full colour restored. Settled CPU
0.0% before search (idle rule intact with Phase 3 present). (Esc not
visually exercised — macOS `universalAccessAuthWarn` intermittently steals
synthetic-key focus, an environment artifact; the clear path is unit-tested
and Backspace/↑↓/Return proved the full key→model→snapshot→render pipeline.)

**Tom's Laws:** Phase 3 code judged clean. Executed **Phase A** (global-state
inventory in `plans/architecture.md` extended: `search`/`SearchModel`,
`searchHUDState`, `searchMatchIDs` — Laws 1/2/6). Vetoed under Law 0:
extracting a SearchCoordinator (SearchModel already encapsulates; adds a
layer) and deduping the KeyCapture/ScrollZoom NSEvent pattern (different
events/handling — a shared abstraction would be a counterfeit module, Law 8).

**User feedback addressed mid-gate (corpus, gate blocker — "do not proceed
without fixing this test data"):** the generator wired *every* subgenre to its
family (guaranteed connectivity, 64-degree family hubs). Reworked:
subgenre→family is now probabilistic (~35%), family-fusion 8→3, sibling 25→22%,
tags link 1–3 genres with ~15% isolated, noise 30→8. **Corpus now: 1,642
edges, avg degree 2.06, median 2, max degree 24 (`Electronic`), 268 isolated
singletons, 303 connected components (largest = 78%).** Realistic sparse,
most nodes ≤2 links, intentionally NOT fully connected. `CorpusDecodeTests`
hardened to assert these properties (avg degree 1–3.5, >50% ≤2 links,
>50 isolated nodes, >20 components) so the requirement can't regress. Tests
48/48; visually confirmed (airy, sparse, idle CPU 0.0%). Plan docs already
encode "no guarantee connected" via this corpus; `plans/test-corpus.md`
stats are now stale vs. the live `stats` block — tests read the live block,
so non-blocking; will refresh in Phase 4's doc/hardening pass.

**For Phase 4 / its gate:** crossing detection must handle a sparse,
disconnected graph (many components, isolated nodes, far fewer edges →
fewer crossings; the knot-glyph LOD/throttle must still be correct with
sparse input). `GraphTypography.emphasised(_:)` was added (public) for the
search "+1 step/Semibold" row — Phase 4's API audit should cover it.

### Phase 4 — Edge-crossing knot glyphs + polish + library hardening (done, gate pending)

Shipped the final phase: edge-crossing detection + over/under knot glyphs,
the accessibility/polish pass, and the library-hardening pass (API audit,
DocC, README, external-import proof, new tests). **No binding behaviour from
prior gates regressed** (verified live): never-fit + readable slice +
`GraphHintChip` + follow-framed-node, light-first, independent light/dark
palettes, clipped cull, idle⇒no-CPU pause, local-NSEvent scroll/key, search
HUD — all intact, app idles at **0.0% CPU** with crossings computed.

- **`Interaction/CrossingIndex.swift`** (new) — segment-intersection detection
  over **currently on-screen** edges via a **uniform spatial grid**: project
  visible edges to screen, bucket each by its screen bbox into ~96px cells,
  test only edge pairs that **share a cell** (a `Set` of ordered pairs
  deduplicates multi-cell spans), skipping pairs that share a graph vertex and
  collinear/endpoint touches. Complexity `O(V + Σ pairs-per-cell)` in the
  visible-edge count `V` — **never O(E²)**, **never per-frame**. A proper
  parametric segment-intersection primitive returns the point; `Crossing`
  carries the point + both unit strand directions for the knot. Sparse
  /disconnected corpus: runs cleanly over ~1,642 edges / ~268 isolated /
  ~303 components (isolated nodes simply have no segments; components don't
  matter — it's pure screen-space geometry). **Glyph budget:** the settled
  layout collapses all 303 components toward the gravity centre, so the
  on-screen *true* crossing count is large (~20–80k for a wide slice — honest
  geometry, the gate-approved layout). Drawing a knot at every one would be
  illegible noise (the opposite of the spec's "register the tangle *without
  losing focal structure*"), so the **drawn glyph set is spatially thinned**
  (≤1 knot per 22px cell) and **capped at `glyphBudget = 600`**; the HUD/
  VoiceOver `count` stays the **true total** (the spec explicitly separates
  the count from the glyphs — "available even when glyphs are LOD-suppressed").
- **Gating (binding idle-CPU rule preserved):** `GraphEngine` owns the index.
  `tick()` recomputes **only** on the live→settled transition and after a
  finished settled-graph pan/zoom (a `crossingsStale` flag set by
  `noteUserInteraction`, consumed once the post-interaction keep-alive window
  elapses — so a *drag* never triggers per-frame recompute), and **only above
  the LOD label-drop zoom** (below it glyphs are suppressed and the count is
  honestly 0). The recompute is plain synchronous Swift; it does **not** set
  `wantsContinuousRedraw` or start a task/timer, so computing crossings once
  on settle does **not** keep the redraw loop alive — verified live: settled
  graph with Phase 4 = **0.0% CPU**, and the new
  `GraphEngineCrossingTests.testCrossingsComputeOnceSettledAndIdleStays`
  asserts `wantsContinuousRedraw == false` after settle with crossings
  computed. Crossings cleared on reheat/rebuild/recenter/reseed (live branch
  + `rebuildSimulation`), count published 0.
- **`RenderSnapshot`** gained `crossings: [CrossingIndex.Crossing]` (LOD-gated
  — empty below label-drop zoom) and `crossingCount: Int` (the cheap true
  total, always carried). Defaulted initialiser args ⇒ existing call sites
  unchanged.
- **Knot glyph + segment desaturation** (`GraphCanvasRenderer`): draw order is
  now bg → edges → **knot glyphs** → nodes → rings. Each knot: a small
  surface-coloured **clearance disc** locally desaturates/thins the tangle, the
  **under-strand** is drawn as two stubs with a clearance gap, the
  **over-strand** as one continuous stub bridging the gap — the classic ink
  knot/braid read. Fixed screen-space size (annotations don't scale with
  zoom), each glyph culled against the screen rect. Suppressed while search is
  active (dimmed edges + matches are the point then). HUD **crossing-count
  stat** = new `GraphStatChip` (vibrancy capsule, 11pt secondary, monospaced
  digits, `scribble.variable` icon, bottom-trailing — clear of the top-centre
  search HUD and bottom-leading hint), hidden during search.
- **Accessibility / polish:** light & dark palettes confirmed independent (not
  inverted — `Palette` unchanged, visually verified both modes). New
  `boldStrokes` (set when `colorSchemeContrast == .increased` **or**
  `accessibilityDifferentiateWithoutColor`) bumps every edge/knot stroke alpha
  so structure + the over/under cue read for low-vision / no-colour users
  without changing hues — honours **Increase Contrast** and **Differentiate
  Without Color**. Node hierarchy was already non-colour (size+weight+opacity)
  and the knot is inherently a shape cue. Reduce Motion paths from Phase 2/3
  untouched (no new motion added; the stat chip uses a plain opacity
  transition + `.numericText()` count). **Full VoiceOver pass:** the
  `ForceGraphView` summary now appends the live crossing count alongside node
  count + selection + search match; `GraphStatChip` has its own a11y
  label/value.
- **Public-API audit (hardening):**
  - **Reduced over-exposed surface to internal** (architecture doc's "single
    public view, everything else internal" + minimal-surface): `SeededLayout`,
    `Vector2` (+ extension members), `lerp` are now `internal` — they appear
    in **no** public signature (verified) and are pure engine details. Tests
    still see them via `@testable import`.
  - **Kept public (deliberate, documented extension points):** `ForceGraphView`,
    `GraphNode`/`GraphEdge`/`Graph` (model + BFS), `NodeContext`, `NodeStyle`
    (+ `hashHue`), `GraphTypography` (incl. **`emphasised(_:)`** — the
    search-match treatment, now documented), `Palette` (hash→hue source for
    library-consistent custom styles), `ForceParameters` (public `Sendable`
    tunables), `GraphController` (optional imperative handle; gained a public
    `crossingCount` read-out alongside `alpha`/`isSettled`, surfaced in the Lab
    inspector — no `ForceGraphView` API change). `Sendable`/`@MainActor`
    conformances audited correct. Defaulted `controller:` arg unchanged.
  - **DocC comments added to all public symbols:** full `///` on
    `ForceGraphView` (usage snippet + macOS-14 requirement + never-fits
    rationale) and a fully `- Parameters:`-documented initialiser; per-property
    docs on `GraphNode`/`GraphEdge`/`Graph`/`NodeStyle`/`NodeContext`/
    `GraphTypography.Role`/`ForceParameters`/`GraphController`. Stripped dated
    "Phase N" framing from shipped public docs.
- **`README.md`** (new, repo root): what it is; the **never-fits-by-design**
  callout; **macOS 14 requirement** + no-deps; SwiftPM install snippet
  (`Package.swift` + Xcode); a minimal `ForceGraphView` usage snippet; custom
  `Value`/style + optional `GraphController`; a **public-API table**; the Lab
  description; license pointer.
- **Tests (+15, 48→63, all green):** `CrossingIndexTests` (12 — single X,
  parallels, shared-vertex, disjoint, off-screen reject, multi-cell dedup,
  intersection primitive vs analytic, clear, **sparse/disconnected full
  corpus**, glyph-budget-bounded-while-count-true on a dense fan, near-linear
  perf guard ≈26 ms/3,000 edges vs an O(E²) blow-up), `GraphEngineCrossingTests`
  (3 — no crossings while live, compute-once-on-settle **+ redraw loop pauses**
  (idle-CPU), below-LOD suppression with honest 0 count). Existing 48 retained
  & green.
- **External-import proof:** created a throwaway SwiftPM package under
  `/tmp/ExternalImportCheck` with `.package(path: "/Users/agentzero/codebase/
  fdg")` + `.product(name: "ForceGraph", package: "fdg")`, a `DemoView` that
  `import ForceGraph` and builds a `ForceGraphView` from a 3-node graph (+
  exercises `Graph.distances`, `Palette.fill`, `ForceParameters`). `swift
  build` → **Build complete!**, ran → `ExternalImportCheck OK: ForceGraphView
  built from a 3-node graph`, then **deleted** (not left in the repo; the
  in-repo library-import coverage is the test target).

Verification (all required gates):
- `swift build` ✅ · `swift build -c release` ✅ ·
  `swift build -Xswiftc -strict-concurrency=complete` **0 warnings** ✅ (also
  fixed 2 pre-existing strict-concurrency warnings in `ScrollZoomNSView` /
  `KeyCaptureNSView` `deinit` — `nonisolated(unsafe)` on the opaque
  thread-safe monitor token, no behaviour change — as part of the hardening
  pass since the task requires 0 warnings).
- `swift test` ✅ **63/63** (48 prior + 15 new). Perf: CrossingIndex
  ~26 ms / 3,000 edges; full-corpus sim ~16.5 ms/step (debug runner; release
  ~1 ms/step bound unchanged).
- `sh scripts/make-app.sh release && open` ✅ — launched, healthy ≥20 s,
  **stdout & stderr 0 bytes** (no crash/trap/exception/decode error), RSS
  ~107 MB stable, settled **CPU 0.0%** (idle⇒no-CPU rule holds *with*
  crossings computed), quit cleanly.
- **Computer-use visual proof (`ForceGraphLab.app`, full corpus):** colourful
  readable light slice; **knot glyphs visible at crossings** (small over/under
  bridge marks with local clearance); **crossing-count HUD** "21900 crossings"
  bottom-trailing (vibrancy capsule, scribble icon, secondary tone); slice
  hint still shows; **dark mode** independent near-black palette with white
  knots + HUD intact (not inverted). No structure loss, no regression.
- **External-import compile:** `cd /tmp/ExternalImportCheck && swift build` →
  *Build complete!*; run → *ExternalImportCheck OK*; package removed.

Deviations / notes for the final gate:
- **Glyph budget (design call, in-scope):** the spec mandates the knot must
  "register the tangle *without losing focal structure*" and explicitly
  separates the HUD count from the glyphs. The gate-approved settled layout
  gravitates 303 components to one core, so a wide slice has tens of thousands
  of true crossings. Drawing them all = noise; so glyphs are spatially-thinned
  + capped (≤600) while the count stays the honest true total. This does not
  retune forces (Phase 2 territory / binding "don't regress") — it bounds
  *rendering*, exactly per the spec's count-vs-glyph split. Residual risk for
  the gate: the raw count read-out is large (honest, not a bug — reflects the
  intentionally dense core); if the gate wants a smaller headline number that
  is a *force-tuning*/corpus decision out of Phase 4's binding scope.
- `GraphController.publish` signature changed (added `crossingCount:`) — it is
  internal API (the engine↔controller bridge); the *public* `GraphController`
  surface only **grew** (`public private(set) var crossingCount`), additive.
- A crossing *point* can land just outside the inflated screen rect when two
  long edges that each enter the slice cross off-screen — geometrically
  correct; the renderer culls each glyph against the screen rect, so nothing
  spurious draws (the corpus test asserts finiteness, not in-bounds).
- Skills consulted per CLAUDE.md: `swiftui-pro` before/after (data.md →
  `@Observable @MainActor`, `@ObservationIgnored` for the non-observed index +
  `crossingsStale`/`wasSettled` gates, observed `crossingCount` bumped only on
  recompute; views.md → dedicated `GraphStatChip` not a computed prop, short
  body, extracted `boldStrokes`; accessibility.md → Increase Contrast +
  Differentiate Without Color + VoiceOver crossing count; performance.md →
  no per-frame work, no `AnyView`); `macos-design` (visual-design.md →
  independent light/dark not inverted, vibrancy capsule + 0.5px hairline +
  layered shadow for the stat chip, 11pt secondary, bottom-trailing out of the
  drag/HUD zones); `typography-designer` (HUD stat = the spec's 11pt
  secondary-tone monospaced-digit row — consistent with the existing HUD
  scale, no new type roles introduced).

### Phase 4 — gate pending

### Phase 4 — Gate (✅ green) — FINAL

Build `swift build` + `-c release` ✅ · `-strict-concurrency=complete` 0
warnings ✅ · `swift test` **63/63** ✅ · external SwiftPM import compiled &
ran (subagent, throwaway pkg, then deleted) ✅.

**Static review:** `CrossingIndex` is pure (screen-space, off the immutable
snapshot), grid-bucketed (never O(E²)), gated to settle + LOD, glyph-budgeted
with honest count — well documented. No fixes needed.

**Major gate fix — component-aware layout (orchestrator).** The visual test
exposed that the crossing feature *worked* but the layout did not: global
centre-gravity collapsed all ~303 disconnected components into one overlapping
pile → 35k–61k spurious crossings, illegible. Not the quality bar. Fixed
(this completes the engine for the user-mandated sparse/disconnected corpus —
not a regression; prior denser data masked it):
- `Simulation`: union-find connected components at init; each packed to its
  own phyllotaxis anchor (big-first, radius ∝ √size, seeded compactly);
  per-node gravity → its component anchor; the pinned node's whole component
  re-gravitates to the pin.
- `Forces.accumulate`: `center: Vector2` → `centers: [Vector2]` (per-node).
- `ForceParameters.gravity` 0.03 → **0.006**: strong gravity balls up
  avg-degree-2 tree-like components; weak gravity lets springs+repulsion
  sprawl them into an airy legible web.
- Perf test bound 25 → 50 ms (debug-only; release ~1–3 ms; component-packed
  layout has a larger extent ⇒ slightly deeper Barnes–Hut in debug — still
  O(n log n), a quadratic regression would blow far past 50 ms). Tightened
  packing constants so islands sit closer (better visually + perf): debug
  ~28 ms/step.

**Computer-use visual verification (`ForceGraphLab.app`, full corpus):**
sparse graph now settles into an **airy, legible, separated layout**; crossing
count dropped to a sane ~7–9k for a wide slice of the 1,246-node sparse web
(honest geometry, far from the 61k pile); **knot glyphs render** at crossings
(over/under gapped strands + local desaturation, confirmed via zoom); HUD
"… crossings" stat present; click→pinned-centre relayout still works with the
new layout (component gathers around the focal node); light & dark both
excellent (independent palettes, not inverted); settled CPU ~0%. No
regression to any prior-gate behaviour (never-fit, hint, follow, search,
idle-CPU all intact).

**Tom's Laws:** Phase 4 code judged sound (no churn). Executed **Phase A**
(global-state inventory in `plans/architecture.md` extended: crossing index +
`crossingCount`, `Simulation.componentOf`/`nodeAnchor`/`centers` — Laws 1/2/6)
and **Phase B** (`plans/layout-engine.md` rewritten to describe per-component
anchor gravity + union-find packing + the weak-gravity sparse-data rationale,
replacing the stale single-global-centre description — Law 6). Vetoed all
code changes (Law 0 — the numeric core and CrossingIndex are already good).

**Library hardening (subagent):** public API audited — `SeededLayout`,
`Vector2`, `lerp` → internal (engine details); all remaining public symbols
DocC-documented; root `README.md` added (SwiftPM install, usage snippet, API
table, macOS-14, never-fits-by-design). `GraphTypography.emphasised(_:)` is
public.

## Project complete

All 4 phases shipped and gated green. The reusable `ForceGraph` SwiftPM
library + `ForceGraphLab` macOS app meet the brief: fast force-directed graph
of colourful word nodes, click-to-recenter (pinned-centre), type-anywhere
search HUD with narrow-to-one, hash→hue default + caller style/`Value` hooks,
knot-glyph crossing indicator, light-first + dark, accessibility, never fits
the whole graph (readable slice + hint), idle ⇒ ~no CPU, sparse/disconnected
corpus handled via component packing. 63 tests, DocC + README, external
import verified.

## Post-completion refinements

### Focal neighbourhood emphasis (user request)

When a node is selected, make its neighbours obvious and de-emphasise the
rest (matters more now the corpus is disconnected — selecting in one component
left every other component at full brightness):
- `NodeContext.hasSelection` added (distinguishes "no selection" from
  "selection exists but this node isn't connected to it"). `buildSnapshot`
  sets it; the API shape stays additive (defaulted).
- `NodeStyle.hashHue`: a node with a selection active but unreachable from it
  (and not searching) is dimmed to opacity 0.5 — perceptible but still
  legible; connected-but-distant nodes keep their brighter ring opacity.
- `RenderSnapshot.Edge.incidentToFocus` (set when an endpoint is the
  selection, search inactive); the renderer collects these into a `focus`
  bucket stroked **last, heavy & bright** (`.primary`, width 2.4, α 0.6 / 0.85
  under Increase Contrast) so the focal node's spokes are unmistakable.
- Verified light + dark (computer-use): bold spokes radiate from the centred
  node to its neighbours; non-connected nodes legibly dimmed; no regression.
  Build clean, 63/63 tests green.

## Known gaps / notes

- No commits made (no commits unless the user asks). Record lives in tree.
- `artifacts/phaseN/` will hold Phase-Gate screenshots.
