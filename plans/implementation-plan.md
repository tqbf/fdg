# Implementation Plan — 4 Phases

Each phase = **one dedicated subagent, strictly sequential**. A
[Phase Gate](phase-gate.md) runs after each before the next begins. Every
phase ends with a visibly demoable Lab app.

Read alongside: [architecture](architecture.md) · [layout-engine](layout-engine.md)
· [rendering-and-styling](rendering-and-styling.md) ·
[interaction-and-search](interaction-and-search.md) · [test-corpus](test-corpus.md).

---

## Phase 1 — Foundation: package, model, corpus, static render

**Goal:** a colorful static graph drawn from the real corpus, pannable/
zoomable, with hit-testing — no simulation yet.

Scope:
- `Package.swift`: macOS 14 platform; library product `ForceGraph`; executable
  `ForceGraphLab`; test target. No dependencies.
- Public model: `GraphNode<Value>`, `GraphEdge`, `Graph<Value>` (adjacency +
  BFS distance). `NodeContext`, `NodeStyle`, default **hash→hue** resolver +
  caller `style` callback plumbing. `Vector2` helpers.
- `Viewport` (pan/zoom/fit/center-on) + manual spatial hit-testing.
- `GraphCanvasRenderer` v1: nodes (capsule + label) + edges from a
  **deterministic seeded initial layout** (golden-angle spiral). LOD culling +
  label-drop scaffold in place.
- `ForceGraphView` public view (`@State GraphEngine`, `TimelineView`+`Canvas`).
- `ForceGraphLab`: window (no sidebar, sparse 50px drag region), `CorpusLoader`
  for `corpus/genres.json`, toolbar (refit, appearance), empty state.
- Tests: model/adjacency/BFS, hash→hue stability, viewport transforms,
  corpus decodes (1,594/16,960).

**Gate demo:** launch Lab → full colorful graph visible; scroll-zoom and
drag-pan are smooth; clicking a node logs/highlights it; light/dark both sane.

**Exit conditions:** builds (debug+release), tests green, renders the full
corpus without stutter while panning, public API matches the architecture doc.

---

## Phase 2 — Force engine + pinned-center focus

**Goal:** the graph lives — settles organically and is fast; clicking a node
pins it center and the graph re-settles around it.

Scope:
- `Quadtree` (Barnes–Hut, preallocated, reused per step).
- `Forces` (weighted springs, repulsion, gravity/centering) + `Integrator`
  (velocity-Verlet, alpha cooling) + `Simulation` (fixed-dt step, reheat,
  idle-when-settled).
- Sim decoupled from render; `GraphEngine` publishes immutable
  `RenderSnapshot`; offload step to a detached `Task` if over frame budget.
- Selection → pin at viewport center + reheat + neighbor impulse; `Viewport`
  animated recenter (Reduce-Motion aware).
- Lab inspector v1: live force knobs, reseed, refit, settle/alpha readout.
- Tests: energy decreases & alpha converges; Barnes–Hut ≈ brute-force within
  ε; **perf regression bound** for N steps over the full corpus.

**Gate demo:** Lab → graph visibly settles from the spiral into clusters; FPS
stays smooth on 1,594 nodes; click a hub (e.g. `Electronic`) → it snaps to
center and the graph re-lays-out around it, settling quickly; idle = no CPU.

**Exit conditions:** interactive framerate on the full corpus, click-to-
recenter feels snappy, no main-thread stalls, sim idles when settled.

---

## Phase 3 — Type-anywhere search HUD + focus legibility

**Goal:** start typing → instantly find/highlight nodes; narrowing to one
centers it; the focal neighborhood is supremely legible.

Scope:
- `KeyCaptureView` (NSViewRepresentable, first-responder over Canvas).
- `SearchModel`: incremental matching + ranking (prefix > word-boundary >
  fuzzy), match set, narrow-to-one detection.
- Search HUD: floating vibrancy panel, SF Mono query, match count, kbd hints;
  slide/fade in; `Esc` clears, `Return` selects top (→ relayout), `↑/↓`
  cycles+centers; `⌘F` alt-summon.
- Visual: matches full-color + Semibold + pulse; non-matches dim to ~0.18
  (never hidden); match-to-match edges stay lit.
- Focus legibility: ring-based type scale (selected 22/Bold → distant
  12/Regular/0.7), neighbor emphasis, label de-clutter via LOD.
- Reduce-Motion + Dynamic Type + a VoiceOver summary.
- Tests: matching/ranking correctness, narrow-to-one, query edit/clear,
  distance→type-step mapping.

**Gate demo:** Lab → type `tech` → matches light up, rest dims, HUD shows
count; keep typing to one match → it eases to center, big and bold; `Esc`
restores; `Return` on a match → pinned-center relayout.

**Exit conditions:** search feels instant on the full corpus, HUD matches the
macOS command-palette idiom, focal hierarchy is unmistakable, motion/a11y
respected.

---

## Phase 4 — Edge-crossing knot glyphs + polish + library hardening

**Goal:** crossings are always legible; the control is shippable as a library.

Scope:
- `CrossingIndex`: uniform-grid crossing detection over *visible* edges,
  recomputed only on settle + above LOD zoom (never O(E²), never per-frame).
- Render: knot "over/under" glyph at each crossing; crossing segments
  desaturated/thinned; HUD live crossing count.
- Polish: independent light/dark palettes (not inverted), layered HUD shadows,
  hairline rings, all transitions value-bound, Reduce-Motion paths,
  Increase-Contrast, full VoiceOver pass.
- Hardening: finalize/auditpublic API, access control, `Sendable`; DocC
  comments; `README.md` with install + usage snippet; `ForceGraph` consumable
  via SwiftPM by an external package; snapshot + perf tests in CI-runnable form.
- Lab: final inspector (crossing toggle, all knobs), polished empty/error
  states, appearance toggle.

**Gate demo:** Lab on full corpus → visible tangles show knot glyphs +
dimmed crossing strands; HUD crossing count updates on settle; toggle
light/dark, Reduce Motion; confirm an external SwiftPM target can `import
ForceGraph` and render a tiny graph.

**Exit conditions:** library imports cleanly from outside, docs/README present,
all gates green, performance bounds hold, UI passes macOS/typography review.

---

## Definition of done (whole project)

Importable `ForceGraph` SwiftPM library + `ForceGraphLab` app; smooth at
~1,500 nodes; click-to-recenter; type-anywhere search with narrow-to-one
centering; hash→hue default + caller style/`Value` hooks; knot-glyph crossing
indicator; light/dark + accessibility; tests + docs; every Phase Gate green.
