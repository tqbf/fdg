# Interaction & Search

## Viewport: pan / zoom

> **Never fit the whole graph.** It does not and should not fit on screen
> (binding direction from the user, Phase 1 gate). There is no `fit()`. We
> open at `Viewport.readableScale` (labels comfortably readable) centred on a
> random populated-but-not-mega-hub node, and show a dismissable
> `GraphHintChip` ("Slice of N nodes · drag to pan · scroll to zoom") that
> auto-hides on the first pan/zoom. The view is a fast, **clipped** slice:
> only on-screen nodes/edges are drawn.

- `Viewport` holds `scale` + `translation`; converts model↔screen.
- Pan: drag. Zoom: scroll / magnify, zoom toward cursor. Scroll/magnify is
  captured via a **local `NSEvent` monitor** (an overlay NSView returning
  `nil` from `hitTest` never receives `scrollWheel` — do not reintroduce that).
- `center(on:animated:)` eases a node to the viewport center (used by
  selection + search narrow-to-one), preserving the readable scale.
- Recenter animation: spring, ~0.45s; under Reduce Motion → 0.2s crossfade.
- Min/max zoom clamps; LOD thresholds keyed off `scale` (see rendering doc).

## Hit-testing & hover

- Pointer → model space → nearest node within capsule bounds (spatial index,
  not SwiftUI hit-testing).
- **Hover** (macOS): `.onContinuousHover`; hovered node gets a subtle ring +
  raised draw order + tooltip-ish emphasis. Cursor → pointing hand over nodes.
- **Click** a node → set `selection`; engine pins it at center + reheats
  (pinned-center force sim). Click empty space → clear selection, reheat.
- **Double-click / Return** on a node → `onActivate(node)` (app behavior hook).
- Right-click → optional context menu surface (hook only; Lab shows "Copy label").

## Type-anywhere search HUD

The headline affordance. No always-visible field — the user just starts typing
over the graph and a minimal floating HUD appears (command-palette idiom from
macos-design: floating, vibrancy, backdrop, Esc to dismiss).

Behavior:
- A `KeyCaptureView` (NSViewRepresentable) keeps first-responder over the
  Canvas and forwards key events. First printable character:
  - Spawns the HUD: a small floating panel, top-center, `.regularMaterial`,
    12px corner radius, layered shadow, slides+fades in (~0.18s).
  - Shows the query in SF Mono and a live match count + a "↩ to focus · esc
    to clear" hint with `<kbd>`-style chips.
- Matching: case-insensitive. Rank = exact prefix > word-boundary prefix >
  subsequence/fuzzy. Updates every keystroke.
- Visual: matches keep full color + Semibold + a gentle pulse; **non-matches
  dim to ~0.18 opacity** (never removed — the graph shape stays readable).
  Edges between two matches stay lit; others dim with their nodes.
- **Narrow-to-one**: when exactly one node matches, `Viewport.center(on:)`
  eases it to the middle and gives it the focal type treatment (it is *not*
  auto-selected/pinned unless the user presses Return — centering ≠ relayout).
- Keys: Backspace edits; `Esc` clears query, dismisses HUD, restores full
  color, no relayout; `Return` selects the top match (→ pinned-center relayout)
  and dismisses the HUD; `↑/↓` cycles among matches (centers each).
- `⌘F` is an alternate way to summon the HUD (discoverability); typing alone
  is the primary path. Every primary action has a shortcut (macOS rule).

## Edge-crossing indicator (Phase 4)

User chose **knot glyph + dim**.
- `CrossingIndex` finds segment intersections among *currently visible* edges
  using a uniform spatial grid (bucket by cell, test only edges sharing a
  cell) — never O(E²) over 16,960 edges.
- Recompute policy: only when the layout is settled (alpha < threshold) or on
  an explicit settle event, and only above the LOD zoom threshold. Never per
  frame during simulation.
- Render: at each crossing point draw a small "over/under" knot mark (one
  strand bridged over the other); the two crossing segments are slightly
  desaturated/thinned near the crossing so the eye registers the tangle
  without losing the focal structure.
- A HUD stat shows the live crossing count (cheap, always available even when
  glyphs are LOD-suppressed).

## Lab app (developer harness)

Single-window macOS app, **no sidebar** (single-purpose utility; macos-design:
skip sidebar when nav is minimal). Top ~50px is the draggable title region and
stays sparse. Layout:
- Center: the `ForceGraphView` filling the window.
- A collapsible right inspector (toggle in toolbar) with live knobs: force
  constants, node sizes, palette mode, LOD thresholds, corpus size, reduce-
  motion override, "reseed", "refit". Knobs exist so we can *tweak and perfect
  the control* — that is the Lab's whole job.
- Toolbar: corpus picker, refit, inspector toggle, appearance (light/dark).
- Empty state if corpus fails to load (clean, centered, one CTA to pick a file).
