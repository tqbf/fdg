# ForceGraph — Master Plan & Documentation Index

A reusable SwiftUI control: a fast, lively, colorful **force-directed graph of
word nodes** (initial use case: music genres + tags), shipped as a SwiftPM
library, with a "Lab" test app for tweaking and perfecting it.

> New here? Read this file, then `PROGRESS.md`. Together they bring you fully
> up to speed. Deep detail lives in `plans/`.

## What we are building

| Requirement | Decision |
|---|---|
| Distribution | SwiftPM package. Library product `ForceGraph` + macOS app target `ForceGraphLab`. |
| Platform | **macOS 14 Sonoma+ only.** `@Observable`, `Layout`, mature `Canvas`/`TimelineView`. |
| Scale | Smooth at **~1,500 nodes** (test corpus: 1,594 nodes / 16,960 edges). |
| Nodes | Colored, styled **words** (labels). Caller attaches arbitrary `Value` data per node. |
| Layout | Lightweight force-directed: velocity-Verlet + Barnes–Hut quadtree + weighted springs. |
| Focus | Click a node → it is **pinned at center**, sim reheats and re-settles ("pinned-center force sim"). |
| Search | **Type-anywhere HUD**: start typing over the graph, live highlight/dim, narrow-to-one auto-centers. |
| Coloring | Default **stable hash → hue**; caller may override via a style callback. **Light is the primary mode** (most host UIs are light); dark independently designed. |
| Crossings | **Knot glyph + dim**: small over/under marker at each crossing, crossing segments desaturated. |
| Viewport | **Never fit the whole graph** — it never fully fits, by design. Open at a readable zoom centred on one node, with a dismissable on-screen hint. Fast, clipped scrolling: only on-screen nodes drawn. |
| Feel | Fast (60fps render target, idle = ~no CPU), lively, colorful. Edge crossings tolerated but always *legible*. |

## Documentation index

- [`plans/implementation-plan.md`](plans/implementation-plan.md) — **the 4-phase build plan** (headline doc).
- [`plans/architecture.md`](plans/architecture.md) — package layout, public API, module boundaries, data flow.
- [`plans/layout-engine.md`](plans/layout-engine.md) — the force simulation: integrator, quadtree, forces, cooling, pinning.
- [`plans/rendering-and-styling.md`](plans/rendering-and-styling.md) — Canvas rendering, style resolver, typography scale, palette, light/dark.
- [`plans/interaction-and-search.md`](plans/interaction-and-search.md) — pan/zoom, selection, hover, the type-anywhere HUD, crossings UI.
- [`plans/test-corpus.md`](plans/test-corpus.md) — corpus schema, generator, how to regenerate / resize.
- [`plans/phase-gate.md`](plans/phase-gate.md) — the QA battery + Tom's Laws procedure run after every phase.

## Execution model

Each phase is implemented by **one dedicated subagent, strictly sequential**
(never in parallel). After each phase a **Phase Gate** runs
(`plans/phase-gate.md`): build, tests, SwiftUI/macOS/typography review, a
computer-use visual+interaction test of the running Lab app, then `toms-laws`
— any plan it returns is executed automatically. `PROGRESS.md` is updated
after every gate so the run is fully resumable.

## Naming / conventions

- Package: `ForceGraph`. Library module: `ForceGraph`. App target: `ForceGraphLab`.
- One Swift type per file. Folder layout by concern (see architecture doc).
- `@Observable @MainActor` models; `@State` ownership; no `ObservableObject`.
- No third-party dependencies.
