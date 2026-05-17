# Architecture

## Package layout

```
Package.swift                      # macOS 14 platform; library + app products
Sources/
  ForceGraph/                      # the reusable library (public API)
    Model/
      NodeID.swift                 # typealias / wrapper for node identity (String)
      GraphNode.swift              # GraphNode<Value>: Identifiable
      GraphEdge.swift              # GraphEdge: Identifiable, weighted, undirected
      Graph.swift                  # Graph<Value>: nodes + edges + adjacency, BFS distance
    Engine/
      Vector2.swift                # SIMD2<Double> helpers
      Quadtree.swift               # Barnes–Hut spatial tree (repulsion)
      Forces.swift                 # repulsion / spring / gravity / centering
      Integrator.swift             # velocity-Verlet step, alpha cooling
      Simulation.swift             # owns positions/velocities; one fixed-timestep step()
    Rendering/
      Palette.swift                # hash→hue default + light/dark ramps
      NodeStyle.swift              # resolved per-node visual style (struct)
      NodeContext.swift            # selected/distance/match info passed to style callback
      StyleResolver.swift          # default resolver + caller override plumbing
      GraphTypography.swift        # the type scale (see rendering doc)
      GraphCanvasRenderer.swift    # pure draw routine: (snapshot, viewport) -> Canvas calls
    Interaction/
      Viewport.swift               # pan/zoom transform (model<->screen), fit, center-on
      CrossingIndex.swift          # throttled edge-crossing detection (spatial grid)
      SearchModel.swift            # query, matching, match set, narrow-to-one
      KeyCaptureView.swift         # NSViewRepresentable: focus + raw key events
    GraphEngine.swift              # @Observable @MainActor facade tying it together
    ForceGraphView.swift           # THE public SwiftUI control
  ForceGraphLab/                   # macOS test/dev app (not shipped to consumers)
    ForceGraphLabApp.swift
    LabContentView.swift
    LabInspectorView.swift         # live knobs: forces, sizes, palette, corpus picker
    CorpusLoader.swift             # loads corpus/genres.json
Tests/
  ForceGraphTests/                 # unit + perf tests
corpus/genres.json                 # bundled test corpus (resource of ForceGraphLab)
artifacts/phaseN/                  # screenshots captured by each Phase Gate
```

> One type per file (swiftui-pro rule). View bodies stay short; extract
> subviews into their own files rather than `@ViewBuilder` computed props.

## Public API (target shape)

```swift
public struct GraphNode<Value>: Identifiable, Sendable where Value: Sendable {
    public let id: String
    public var label: String
    public var value: Value          // caller-associated payload; behavior hooks live here
}

public struct GraphEdge: Identifiable, Sendable {
    public var id: String { "\(a)~\(b)" }
    public let a: String             // node id
    public let b: String             // node id
    public var weight: Double        // 0...1 — scales spring stiffness + visual emphasis
}

/// Info handed to the style callback so callers can react to graph state.
public struct NodeContext: Sendable {
    public let isSelected: Bool
    public let isHovered: Bool
    public let distanceFromSelection: Int?   // BFS hops; nil if no selection / unreachable
    public let isSearchMatch: Bool
    public let searchActive: Bool
    public let degree: Int
}

public struct NodeStyle: Sendable {
    public var fill: Color
    public var textColor: Color
    public var fontSize: CGFloat
    public var fontWeight: Font.Weight
    public var capsulePadding: CGSize
    public var opacity: Double
    public static func hashHue(_ label: String, _ ctx: NodeContext) -> NodeStyle  // default
}

public struct ForceGraphView<Value: Sendable>: View {
    public init(
        nodes: [GraphNode<Value>],
        edges: [GraphEdge],
        selection: Binding<String?> = .constant(nil),
        style: @escaping (GraphNode<Value>, NodeContext) -> NodeStyle = { GraphNode.defaultStyle($0, $1) },
        onActivate: ((GraphNode<Value>) -> Void)? = nil   // double-click / Return
    )
}
```

Design rules:
- The library renders **labels only**. `Value` exists so the caller's `style`
  callback and `onActivate` can carry app behavior. Library never inspects it.
- Default styling = **stable hash → hue** (vivid, zero-config). Caller callback
  fully overrides; `NodeContext` lets it dim non-matches, emphasize neighbors, etc.
- Single public view. Everything else (engine, quadtree, viewport) is internal.

## Data flow

```
ForceGraphView (@State GraphEngine)
        │  builds Graph<Value> from nodes/edges (once / on change)
        ▼
GraphEngine  @Observable @MainActor
   ├─ Simulation (positions/velocities; stepped at fixed dt)   ◀─ background work via Task
   ├─ Viewport (pan/zoom; center-on animations)
   ├─ SearchModel (query → match set)
   └─ CrossingIndex (recomputed on settle, LOD-gated)
        │  publishes an immutable RenderSnapshot (positions + style inputs)
        ▼
TimelineView(.animation) → Canvas { GraphCanvasRenderer.draw(snapshot, viewport) }
```

- **Sim is decoupled from render.** The simulation advances on its own fixed
  timestep; `TimelineView(.animation)` drives Canvas redraws and reads the
  latest immutable snapshot. No per-node SwiftUI views (1,500 views = death).
- `GraphEngine` is the only `@Observable`. The Canvas reads a value-type
  `RenderSnapshot` to avoid churn; expensive math never runs in `body`.
- Heavy passes (quadtree build, crossing detection) are plain Swift on the
  engine; if they exceed frame budget they move to a detached `Task` and
  publish back on the main actor.

## Global mutable state inventory (Thomas' Laws 1 & 2)

The complete catalogue of shared mutable state. Every entry is ESSENTIAL
domain state or carries a falsifiable performance justification; there are no
singletons, no `static var`s, no thread-locals, no context threaded >3 levels.

| State | Kind | Justification |
|---|---|---|
| `GraphEngine` (`@Observable @MainActor`) | Essential | The documented central model: owns graph, positions, viewport, selection, hover. This *is* the design idea (one facade), not incidental state. |
| `GraphEngine.cachedSnapshot` + `snapshotDirty` | Perf memo | Falsifiable: without it, `buildSnapshot()` rebuilt ~1,594 nodes + ~3,500 edges and re-ran the style closure **every TimelineView frame** for a static layout. Invalidated only on position/selection/scheme change. Check: profile a static graph — CPU is ~idle, not 60 rebuilds/sec. |
| `GraphEngine.simulation` (`Simulation`, Phase 2) | Essential | The force layout — the single source of truth for `positions`. A `Sendable` *value* type; only `GraphEngine` (main actor) mutates it ⇒ single-writer. Off-main steps a copy and publish back. |
| `GraphEngine.preferOffMain` / `isSteppingOffMain` (Phase 2) | Perf | Concurrency latches for the off-main step safety-valve. Falsifiable: bounded to one layout episode — reset on every reheat/rebuild (Phase 2 Tom's-Laws Phase B), so a transient slow frame can't permanently degrade stepping. |
| `GraphController` (`@Observable @MainActor`, Phase 2) | Essential | Optional caller-owned escape-hatch (`@State`) for imperative tuning/reseed/recenter + inspector read-outs. Bridged to the generic engine via the `GraphControllable` protocol so no `Value` leak. Not required by ordinary callers. |
| `GraphEngine.search` (`SearchModel`, Phase 3) | Essential | The type-anywhere search domain state (query, ranked matches, active index). `@ObservationIgnored` — folded into the cached snapshot, not observed, so keystrokes don't invalidate the view tree. |
| `GraphEngine.searchHUDState` (Phase 3) | Essential | Observed, value-typed snapshot of what the HUD overlay needs (visible/query/count/activeIndex). Bumped only on a query/match/cycle transition, never per frame. |
| `GraphEngine.searchMatchIDs` (Phase 3) | Perf | Mirror of `search.matchIDs` captured at snapshot-build time. Falsifiable: makes the per-edge "both endpoints match" dim test O(1); without it `buildSnapshot` would rebuild a `Set` (or do O(n) scans) for ~1,642 edges every rebuild. |
| `GraphEngine` crossing index + observed `crossingCount` (Phase 4) | Essential | The on-screen edge-crossing set / knot-glyph source. Index `@ObservationIgnored`; `crossingCount` observed for the HUD/VoiceOver. Recomputed only on settle + above LOD — never per frame, never keeps the redraw loop alive (idle-CPU rule preserved). |
| `Simulation.componentOf` / `nodeAnchor` (Phase 4 fix) | Essential | Connected-component id + packed anchor per node. Computed once at init (union-find); the domain layout for sparse, disconnected corpora — gravity pulls each node toward *its component's* anchor so components settle as separated islands, not one collapsed pile. |
| `Simulation.centers` (Phase 4 fix) | Perf | Reused per-step buffer of effective gravity centres. Falsifiable: avoids allocating a 1,594-element `[Vector2]` every `step()`; identical contents to `nodeAnchor` except the pinned component (overridden to the pin). |
| `LabModel` (`@Observable @MainActor`) | Essential | App-level UI state for the Lab harness (corpus, inspector knobs). Not part of the shipped library. |
| `Viewport.zoomRange` / `readableScale` / `labelDropScale` | Constants | `static let` — immutable, not mutable state. |

Future phases (e.g. the Phase 2 simulation) must extend, not bypass, this list.

## Key engineering decisions (rationale)

- **Canvas, not the `Layout` protocol or per-node views.** At ~1,500 nodes the
  view-tree/diffing cost is prohibitive; `Layout` still materializes subviews.
  Immediate-mode `Canvas` + manual hit-testing is the only path to 60fps here.
- **Barnes–Hut O(n log n)** repulsion via quadtree; naive O(n²) is ~2.5M
  pair-ops/step at 1,594 nodes — too slow with headroom for render.
- **Velocity-Verlet + alpha cooling** (d3-force-style): stable, springy, settles.
- **Pinned-center focus**: on select, pin node at viewport center, reheat alpha;
  organic re-settle. Legibility for the focal node is the priority, not global
  aesthetics — matches the product brief.
- **macOS 14 baseline** unlocks `@Observable`, `onKeyPress`, modern `Canvas`.
