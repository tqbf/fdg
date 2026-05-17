# Test Corpus

Deliberately *annoying* input so the layout/perf work is honest.

## Where

- Generator: `corpus/generate_corpus.py` (deterministic, `SEED=20260516`).
- Output: `corpus/genres.json` (committed; ~2 MB).
- Regenerate: `python3 corpus/generate_corpus.py`.
- Resize: edit `TARGET_SUBGENRES` / `TARGET_TAGS` at the top, rerun. Bump the
  noise-edge count / `cross-fusion` probability to make it tangle harder.

## Current stats

| Metric | Value |
|---|---|
| Nodes | 1,594 |
| Edges | 1,642 |
| Genre/subgenre nodes | 1,174 |
| Tag nodes | 420 |
| Max degree | 24 (`Electronic`) |
| Avg degree | 2.06 (median 2) |
| Isolated nodes (degree 0) | ~268 |
| Connected components | ~303 (largest ≈ 78%) |

> Re-tuned twice from user feedback: first from a dense mesh (16,960 edges,
> avg 21) to realistic-sparse, then to **sparse *and* not fully connected** —
> real tag data has no spanning backbone.

Why it's a good test: it is **deliberately sparse and disconnected**. Most
nodes have only 1–2 links; ~268 are isolated singletons; the graph fragments
into ~303 components rather than one tidy mesh. Subgenre→family is
*probabilistic* (only ~35% attach), so families are modest hubs (max degree
~24), not stars. The layout/engine, search, and crossing detection must all
cope with isolated nodes and many components — exactly like messy real data.
The exact counts drift if regenerated; tests assert *properties* (sparsity,
≤2-degree majority, isolated nodes, many components) via the live `stats`
block, not magic numbers.

## Schema (`genres.json`)

```jsonc
{
  "version": 1,
  "generatedBy": "corpus/generate_corpus.py (seed=20260516)",
  "stats": { "nodes": …, "edges": …, "genres": …, "tags": …,
             "maxDegree": …, "maxDegreeNode": "…", "avgDegree": … },
  "nodes": [
    { "id": "g:family:rock",
      "label": "Rock",
      "kind": "genre",                 // "genre" | "tag"
      "data": { "family": "rock", "popularity": 0.91 } }
    // tag node: { "id":"t:mood:3","label":"Hypnotic","kind":"tag",
    //             "data": { "facet":"mood","synthetic":false,"popularity":0.7 } }
  ],
  "edges": [
    { "a": "g:family:rock", "b": "g:sub:rock:4",
      "weight": 0.93,                  // 0..1 — spring stiffness + visual emphasis
      "kind": "family-sub" }           // family-sub|family-fusion|sibling|
                                       // cross-fusion|tag-genre|tag-tag|noise
  ]
}
```

Edges are **undirected** and de-duplicated (max weight kept on collision).

## Mapping to the public API

`CorpusLoader` (in `ForceGraphLab`) decodes this into
`[GraphNode<CorpusMeta>]` + `[GraphEdge]`, where `CorpusMeta` carries
`kind`/`family`/`facet`/`popularity` — exercising the generic `Value` payload
and the style callback (e.g., genres vs tags get different default treatment
in the Lab via the callback, while the library's built-in default stays pure
hash→hue). `weight` and `kind` feed spring stiffness and edge styling.

## Smaller corpora

The Lab's corpus picker can subset the JSON (first N families, or a node
cap) for quick iteration and for snapshot tests that need a deterministic
small graph. Keep the full corpus as the perf-gate input.
