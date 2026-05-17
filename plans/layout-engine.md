# Layout Engine

Lightweight, fast force-directed layout. Target: settle ~1,594 nodes /
16,960 edges while keeping the render at 60fps.

## State

Per node `i`: position `p[i] ∈ ℝ²`, velocity `v[i] ∈ ℝ²` (both `SIMD2<Double>`).
Stored in flat arrays indexed by a stable integer (id → index map built once).

Global `alpha` (heat), `alphaTarget`, `alphaDecay`, `velocityDecay`.

## Forces (per step)

1. **Repulsion (Barnes–Hut).** Build a quadtree over current positions each
   step. For each node, traverse: if a cell's `size / distance < theta`
   (θ ≈ 0.9) treat the cell as one aggregate mass at its center of mass;
   else recurse. Force `∝ -k_r / d²` with a minimum distance clamp to avoid
   blow-ups. This is the O(n log n) core — naive all-pairs is banned.
2. **Springs (edges).** Hooke toward rest length `L`, stiffness scaled by
   `edge.weight`: `F = -k_s · weight · (d - L) · û`. Heavier edges pull tighter.
3. **Per-component gravity.** Real corpora are sparse and *disconnected*
   (hundreds of components, many isolated singletons). A single global centre
   collapses every component onto one point — an illegible pile with tens of
   thousands of spurious crossings. Instead, at `Simulation` init a **union-find
   computes connected components**, each is **packed to its own anchor** (a
   phyllotaxis spiral, big components first, radius ∝ √size, seeded compactly),
   and gravity pulls each node toward *its component's* anchor
   (`F ∝ -k_g · (p - anchorₖ)`). `k_g` is deliberately **weak** (~0.006): on an
   avg-degree-≈2 graph strong gravity balls up tree-like components — springs +
   repulsion must dominate so each sprawls into an airy web; gravity only needs
   to keep singletons near their slot.
4. **Pinned node.** The selected node (if any) is *pinned*: its position is
   forced to the viewport center each step and its velocity zeroed. Its **whole
   component re-gravitates to the pin** (the focal neighbourhood gathers around
   it) while other components stay at their anchors. Forces are still computed
   *from* the pinned node onto others (it stays a repeller/spring anchor).

Tunables (exposed in the Lab inspector): `k_r`, `k_s`, `L`, `k_g`, `theta`,
`velocityDecay`, `alphaDecay`.

## Integrator — velocity-Verlet with cooling

```
for each non-pinned node i:
    a       = F[i] / mass            # mass = 1 + degree*massScale (hubs heavier)
    v[i]    = (v[i] + a*dt) * velocityDecay
    p[i]   += v[i] * alpha           # alpha scales displacement (cooling)
alpha += (alphaTarget - alpha) * alphaDecay
```

- Fixed `dt`. Sim steps are decoupled from render frames: run N steps per
  frame while `alpha > alphaMin`, then idle (no steps, no CPU) until disturbed.
- **Reheat** on: initial load, node selection, window resize-to-fit, drag.
  Reheat = set `alpha = 1`, `alphaTarget = 0`.
- `velocityDecay` (~0.6) damps oscillation; `alphaDecay` (~0.0228) ≈ d3
  default → settles in ~300 steps.

## Quadtree

- Region tree, 4 children, built per step from the live position array.
- Each node stores aggregate mass + center of mass for Barnes–Hut.
- Build is O(n log n); reuse buffers across steps (no per-step allocation
  churn — preallocate, reset indices). This is the hot path; keep it
  allocation-free and `@inlinable` where it pays.

## Pinned-center focus (the headline interaction)

On selection of node `s`:
1. Mark `s` pinned at `viewport.center` (model space).
2. `reheat()` (`alpha = 1`).
3. Optionally give one-ring neighbors a small outward impulse so they fan
   around `s` immediately (snappier perceived response).
4. Sim re-settles around the fixed focal node; Viewport may also animate a
   recenter so `s` ends visually centered (see interaction doc).

We deliberately do **not** chase classic global force aesthetics — only the
focal node's neighborhood must read cleanly.

## Performance budget & guardrails

- Step target: ≤ ~6 ms for 1,594 nodes (leaves >10 ms for render at 60fps).
- If a step blows the budget: (a) cap steps/frame to 1, (b) raise `theta`
  toward 1.2 under load, (c) move the step onto a detached `Task` and publish
  snapshots back on the main actor (still single-writer).
- Idle when settled: zero steps, zero redraw work beyond what TimelineView
  coalesces. "Fast" includes "uses no CPU when nothing moves."
- Determinism: seed initial positions from a hash of node id (phyllotaxis /
  golden-angle spiral) so layouts are reproducible for snapshot tests.

## Test hooks

- `Simulation.step()` is pure given state — unit-test energy decreases and
  alpha converges.
- Quadtree: property test that Barnes–Hut force ≈ brute force within ε for
  small N at small θ.
- Perf test: assert N steps for the full corpus complete under a wall-clock
  bound (regression guard).
