# Rendering, Styling & Typography

## Renderer

> **Light is the primary mode** (most host UIs are light). Both schemes are
> independently designed (not inverted); the default `hashHue` resolver picks
> per `NodeContext.colorScheme`. **The snapshot is cached** in `GraphEngine`
> (dirty flag, invalidated on position/selection/scheme change) and emitted
> **pre-ordered** for draw — the renderer never rebuilds or re-sorts per
> frame; it only draws culled on-screen nodes. Idle ⇒ ~no CPU.

Single `Canvas` inside `TimelineView(.animation)`. `GraphCanvasRenderer.draw`
is a pure function of `(RenderSnapshot, Viewport, colorScheme)`:

Draw order (back to front):
1. Background (solid — content area is opaque, never blurred).
2. **Edges.** One `Path` per stroke-style bucket (batch by width/opacity to
   minimize state changes). Crossing segments drawn dimmed/desaturated.
3. **Knot glyphs** at crossing points (Phase 4) — small over/under marks.
4. **Nodes.** Capsule fill + label. Hubs/selected drawn last (on top).
5. **Selection / hover ring**, focus emphasis on neighbors.
6. HUD overlays are *SwiftUI views above the Canvas*, not drawn in it.

Performance rules (swiftui-pro):
- No `AnyView`; no expensive work in `body`; renderer takes a value snapshot.
- Level-of-detail: below a zoom threshold, skip label text (draw dots/
  capsules only), skip knot glyphs, and cull nodes/edges outside the viewport
  rect. LOD is what keeps 1,594 nodes at 60fps when zoomed out.
- Resolve text once via `context.resolve(Text(...))`; reuse resolved symbols.
- Hit-testing is manual against the snapshot (quadtree or grid), not views.

## Color / palette

Default = **stable hash → hue**:
- `hue = (stableHash(label) mod 360)`; fixed saturation/brightness ramps tuned
  per `colorScheme`. Same label ⇒ same color, always. Vivid and lively by
  default, zero configuration.
- Light vs dark are **designed independently, not inverted** (macos-design
  rule): dark mode uses more spread, more vibrant fills on near-black
  (#1C1C1E) — never pure black; light mode uses slightly darker, less
  saturated fills on near-white for contrast.
- Caller's `style` callback can fully override fill/text/size/weight using
  `NodeContext` (selection, BFS distance, search match, degree).

Contrast: pick label text color (near-white vs near-black) by the fill's
luminance so labels stay WCAG-AA legible on every generated hue.

## Typography (from typography-designer + macOS HIG)

Font: the system stack — `Font.system`. SF Pro Display ≥ 20pt, SF Pro Text
below (the system handles the optical switch). Monospaced (`SF Mono`) for the
search-HUD query and shortcut chips.

**Node label type scale** — hierarchy via *size + weight + opacity*, not color
alone (color is owned by the palette):

| Role | Size | Weight | Opacity | Notes |
|---|---|---|---|---|
| Selected (focal) node | 22 | Bold | 1.0 | Tracking −0.02em; the anchor, unmistakable |
| Ring-1 neighbors | 16 | Semibold | 1.0 | Directly related to focus |
| Ring-2 | 13 | Medium | 0.92 | Body-ish |
| Ring-3+ / distant | 12 | Regular | 0.7 | De-emphasized via opacity, not lighter weight |
| Search match (any ring) | +1 step, Semibold | | 1.0 | Plus a lively pulse/scale |
| Search non-match (search active) | current | Regular | 0.18 | Dimmed, never hidden |
| Hub (high degree, no selection) | 15 | Semibold | 1.0 | Reads as a landmark when idle |

Rules:
- Minimum on-screen label size 11pt; below the LOD zoom threshold, labels are
  dropped entirely rather than rendered illegibly small.
- macOS uses small type — 13pt is "body". Don't inflate.
- HUD query: SF Mono 15 Medium. HUD stats (node/edge/crossing counts,
  match count): 11pt Regular, `--text-secondary` tone.
- De-emphasis is always opacity/secondary-color, never thin weight.

## Light / dark, depth, motion

- Hairline 0.5px low-opacity strokes for rings; layered soft shadows for the
  HUD panel only (content stays flat).
- HUD / overlays use `.regularMaterial` (vibrancy) with saturation boost;
  main graph surface is opaque.
- Every state change animated with a value-bound animation
  (`.animation(_, value:)`, never the value-less form). Selection recenter,
  match pulse, dim/undim all transition. Respect **Reduce Motion**: swap
  spring recenters for crossfades, disable pulsing.
- Accessibility: Dynamic Type influences the base size; VoiceOver summary of
  selection + match count; honor Reduce Motion / Increase Contrast.
