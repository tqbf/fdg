#!/usr/bin/env python3
"""
Deterministic generator for the ForceGraph test corpus.

Produces a large, deliberately *annoying* weighted general graph of music
genres / subgenres / tags: dense hubs, community structure, and intentional
cross-family fusion edges that guarantee plenty of edge crossings — exactly
the kind of input that makes a force-directed layout sweat.

Output: corpus/genres.json   (see plans/test-corpus.md for the schema)

Reproducible: fixed seed. Re-run any time:  python3 corpus/generate_corpus.py
"""

import json
import os
import random

SEED = 20260516
TARGET_SUBGENRES = 1150
TARGET_TAGS = 420

random.seed(SEED)

# --------------------------------------------------------------------------
# Curated seed data (real, recognisable names) — the realistic backbone.
# --------------------------------------------------------------------------

FAMILIES = {
    "rock":        ["Classic Rock", "Hard Rock", "Punk Rock", "Post-Punk", "Garage Rock",
                     "Psychedelic Rock", "Progressive Rock", "Grunge", "Indie Rock", "Shoegaze",
                     "Math Rock", "Krautrock", "Surf Rock", "Art Rock"],
    "metal":       ["Heavy Metal", "Thrash Metal", "Death Metal", "Black Metal", "Doom Metal",
                     "Power Metal", "Progressive Metal", "Sludge Metal", "Djent", "Metalcore",
                     "Nu Metal", "Folk Metal", "Symphonic Metal", "Post-Metal"],
    "electronic":  ["House", "Techno", "Trance", "Drum and Bass", "Dubstep", "Ambient",
                     "IDM", "Breakbeat", "Electro", "Synthwave", "Acid", "Trip Hop",
                     "Hardstyle", "Glitch", "Downtempo", "UK Garage"],
    "hiphop":      ["Boom Bap", "Trap", "Drill", "Conscious Hip Hop", "Cloud Rap",
                     "G-Funk", "Grime", "Lo-Fi Hip Hop", "Crunk", "Hyphy", "Phonk"],
    "jazz":        ["Bebop", "Cool Jazz", "Hard Bop", "Free Jazz", "Modal Jazz",
                     "Fusion", "Swing", "Smooth Jazz", "Acid Jazz", "Spiritual Jazz",
                     "Nu Jazz", "Gypsy Jazz"],
    "pop":         ["Synth Pop", "Dream Pop", "Art Pop", "Power Pop", "Indie Pop",
                     "Hyperpop", "Electropop", "Bedroom Pop", "Baroque Pop", "K-Pop",
                     "J-Pop", "Bubblegum Pop"],
    "folk":        ["Contemporary Folk", "Folk Revival", "Freak Folk", "Anti-Folk",
                     "Folk Rock", "Americana", "Bluegrass", "Old-Time", "Sea Shanty"],
    "soul":        ["Northern Soul", "Neo Soul", "Southern Soul", "Psychedelic Soul",
                     "Blue-Eyed Soul", "Motown", "Funk", "Disco", "Boogie"],
    "classical":   ["Baroque", "Romantic", "Minimalism", "Contemporary Classical",
                     "Opera", "Chamber Music", "Choral", "Serialism", "Neoclassical"],
    "ambient":     ["Dark Ambient", "Drone", "Space Music", "Lowercase", "New Age",
                     "Ambient Dub", "Field Recording", "Tape Music"],
    "world":       ["Afrobeat", "Highlife", "Cumbia", "Samba", "Bossa Nova", "Reggae",
                     "Dub", "Dancehall", "Soca", "Flamenco", "Fado", "Qawwali",
                     "Gamelan", "Mbalax", "Rumba", "Highlife"],
    "blues":       ["Delta Blues", "Chicago Blues", "Electric Blues", "Country Blues",
                     "Jump Blues", "Piedmont Blues", "British Blues"],
    "country":     ["Outlaw Country", "Bluegrass", "Honky Tonk", "Alt-Country",
                     "Country Pop", "Western Swing", "Bakersfield Sound"],
    "experimental":["Musique Concrète", "Noise", "Lowercase", "Plunderphonics",
                     "Sound Collage", "Free Improvisation", "EAI", "Onkyo"],
    "punk":        ["Hardcore Punk", "Pop Punk", "Crust Punk", "Skate Punk",
                     "Anarcho-Punk", "Riot Grrrl", "Emo", "Screamo", "Post-Hardcore"],
    "rnb":         ["Contemporary R&B", "Quiet Storm", "New Jack Swing", "Alternative R&B",
                     "PBR&B", "Gospel"],
    "reggae":      ["Roots Reggae", "Rocksteady", "Ska", "Dub", "Lovers Rock",
                     "Ragga", "Dancehall"],
    "latin":       ["Salsa", "Reggaeton", "Bachata", "Merengue", "Latin Trap",
                     "Tango", "Mariachi", "Norteño", "Tropical"],
    "industrial":  ["EBM", "Power Electronics", "Industrial Rock", "Aggrotech",
                     "Rhythmic Noise", "Dark Electro", "Coldwave"],
    "gospel":      ["Traditional Gospel", "Contemporary Gospel", "Urban Contemporary",
                     "Southern Gospel", "Praise & Worship"],
    "soundtrack":  ["Film Score", "Video Game Music", "Library Music", "Spaghetti Western",
                     "Synth Score", "Trailer Music"],
    "vapor":       ["Vaporwave", "Future Funk", "Mallsoft", "Hardvapour",
                     "Slushwave", "Barber Beats"],
    "lofi":        ["Lo-Fi Beats", "Chillhop", "Jazzhop", "Lo-Fi House", "Sleep Beats"],
    "drumbass":    ["Liquid Funk", "Neurofunk", "Jungle", "Jump-Up", "Darkstep",
                     "Techstep", "Halftime", "Drumfunk"],
}

# Tag facets — the cross-cutting hubs that tangle the graph.
TAG_FACETS = {
    "mood":          ["Melancholic", "Euphoric", "Aggressive", "Dreamy", "Hypnotic",
                       "Uplifting", "Brooding", "Playful", "Ethereal", "Menacing",
                       "Nostalgic", "Triumphant", "Anxious", "Serene", "Sensual",
                       "Bittersweet", "Cathartic", "Sinister", "Tender", "Frenetic"],
    "era":           ["1950s", "1960s", "1970s", "1980s", "1990s", "2000s", "2010s",
                       "2020s", "Pre-War", "Y2K", "Retro", "Futuristic"],
    "region":        ["UK", "Detroit", "Berlin", "Tokyo", "Lagos", "Kingston",
                       "New Orleans", "Bristol", "Gothenburg", "Memphis", "Chicago",
                       "Manchester", "Seattle", "Atlanta", "São Paulo", "Bogotá",
                       "Nordic", "West Coast", "East Coast", "Balkan", "Andean"],
    "instrumentation":["Acoustic Guitar", "Synthesizer", "Saxophone", "808s", "Strings",
                       "Hammond Organ", "Banjo", "Theremin", "Modular Synth", "Brass Section",
                       "Drum Machine", "Mellotron", "Fingerpicking", "Slide Guitar",
                       "Vocoder", "Sitar", "Upright Bass", "Choir"],
    "production":    ["Lo-Fi", "Hi-Fi", "Overdriven", "Reverb-Drenched", "Tape Saturated",
                       "Bit-Crushed", "Sidechained", "Wall of Sound", "Minimal Production",
                       "Heavily Compressed", "Analog Warmth", "Granular", "Dry Mix"],
    "tempo":         ["Slowcore Tempo", "Midtempo", "Uptempo", "Breakneck", "Halftime Feel",
                       "Polyrhythmic", "Swung", "Four-on-the-Floor", "Free Time"],
    "scene":         ["Underground", "Festival", "DIY", "Club", "Bedroom",
                       "Stadium", "Coffeehouse", "Warehouse", "Pirate Radio",
                       "Soundsystem", "Net Label", "Blog Era"],
    "vocal":         ["Falsetto", "Spoken Word", "Growled Vocals", "Whispered",
                       "Choral Harmony", "Auto-Tuned", "Instrumental", "Multilingual",
                       "Call and Response", "Scat"],
}

# Modifiers used to synthesise plausible-sounding extra subgenres.
PREFIX = ["Post-", "Neo-", "Proto-", "Dark", "Deep", "Hard", "Soft", "Progressive",
          "Experimental", "Ambient", "Melodic", "Atmospheric", "Lo-Fi", "Symphonic",
          "Acoustic", "Electro", "Psychedelic", "Industrial", "Cosmic", "Minimal",
          "Avant-", "Future", "Nu", "Raw", "Glitch", "Tech", "Dream", "Noise"]
REGION_PREFIX = ["UK", "Detroit", "Berlin", "Nordic", "West Coast", "Latin", "Afro",
                 "Balkan", "K-", "J-", "Brazilian", "French", "German", "Japanese",
                 "Italian", "Canadian", "Australian", "Memphis", "Bristol", "Chicago"]
SUFFIX = ["Revival", "Fusion", "core", "wave", "step", "gaze", "punk", "hop",
          "tronica", "billy", "grass", " Jazz", " Funk", " Soul", " House", " Techno"]


def synth_subgenre(rng):
    """Build a musically-plausible synthetic subgenre label."""
    style = rng.random()
    base = rng.choice([s for subs in FAMILIES.values() for s in subs])
    head = base.split()[-1]
    if style < 0.35:
        return f"{rng.choice(PREFIX)}{head}".replace("- ", "-")
    if style < 0.6:
        return f"{rng.choice(REGION_PREFIX)} {base}".replace("K- ", "K-").replace("J- ", "J-")
    if style < 0.8:
        suf = rng.choice(SUFFIX)
        return f"{head}{suf}" if suf[0].islower() else f"{head}{suf}"
    return f"{rng.choice(PREFIX)}{head}{rng.choice([s for s in SUFFIX if s[0].islower()])}".replace("- ", "-")


def synth_tag(rng):
    facet = rng.choice(list(TAG_FACETS.keys()))
    if facet in ("mood", "production"):
        return rng.choice(["Hyper", "Semi", "Quasi", "Ultra", "Anti", "Para"]) + \
               "-" + rng.choice(TAG_FACETS[facet]).lower(), facet
    return rng.choice(TAG_FACETS[facet]) + " " + rng.choice(["Variant", "Adjacent",
           "Inflected", "Tinged", "Leaning", "Coded"]), facet


# --------------------------------------------------------------------------
# Build nodes
# --------------------------------------------------------------------------

nodes = {}
edges = []
seen_labels = set()


def add_node(nid, label, kind, data):
    if nid in nodes:
        return False
    nodes[nid] = {"id": nid, "label": label, "kind": kind, "data": data}
    return True


def add_edge(a, b, weight, kind):
    if a == b:
        return
    edges.append({"a": a, "b": b, "weight": round(weight, 3), "kind": kind})


family_ids = {}
for fam, subs in FAMILIES.items():
    fid = f"g:family:{fam}"
    family_ids[fam] = fid
    add_node(fid, fam.replace("rnb", "R&B").replace("drumbass", "Drum & Bass")
             .replace("hiphop", "Hip Hop").replace("lofi", "Lo-Fi").title()
             if fam not in ("rnb",) else "R&B",
             "genre", {"family": fam, "popularity": round(random.uniform(0.7, 1.0), 2)})

# Real subgenres
sub_of = {}  # subgenre id -> family
for fam, subs in FAMILIES.items():
    for s in subs:
        key = s.lower()
        if key in seen_labels:
            continue
        seen_labels.add(key)
        sid = f"g:sub:{fam}:{len(sub_of)}"
        add_node(sid, s, "genre",
                 {"family": fam, "synthetic": False,
                  "popularity": round(random.uniform(0.2, 0.95), 2)})
        sub_of[sid] = fam

# Synthetic subgenres to reach target size
fam_list = list(FAMILIES.keys())
while len(sub_of) < TARGET_SUBGENRES:
    fam = random.choice(fam_list)
    label = synth_subgenre(random)
    key = label.lower()
    if key in seen_labels or not label.strip():
        continue
    seen_labels.add(key)
    sid = f"g:sub:{fam}:{len(sub_of)}"
    add_node(sid, label, "genre",
             {"family": fam, "synthetic": True,
              "popularity": round(random.uniform(0.05, 0.7), 2)})
    sub_of[sid] = fam

# Tags
tag_ids = []
for facet, vals in TAG_FACETS.items():
    for v in vals:
        key = ("tag:" + v).lower()
        if key in seen_labels:
            continue
        seen_labels.add(key)
        tid = f"t:{facet}:{len(tag_ids)}"
        add_node(tid, v, "tag",
                 {"facet": facet, "synthetic": False,
                  "popularity": round(random.uniform(0.3, 1.0), 2)})
        tag_ids.append((tid, facet))

while len(tag_ids) < TARGET_TAGS:
    label, facet = synth_tag(random)
    key = ("tag:" + label).lower()
    if key in seen_labels:
        continue
    seen_labels.add(key)
    tid = f"t:{facet}:{len(tag_ids)}"
    add_node(tid, label, "tag",
             {"facet": facet, "synthetic": True,
              "popularity": round(random.uniform(0.05, 0.6), 2)})
    tag_ids.append((tid, facet))

# --------------------------------------------------------------------------
# Build edges
#
# Real genre/tag data is SPARSE and NOT necessarily connected. Most nodes have
# only 1–2 links; many genres relate to just one other genre; plenty are
# isolated. Families are NOT universal hubs — only some of their subgenres
# point back at them — and there is no spanning backbone, so the graph
# fragments into many components (often hundreds) plus singletons. This mirrors
# messy real-world tag data; the layout/engine must cope with disconnection.
# --------------------------------------------------------------------------

subs_by_fam = {}
for sid, fam in sub_of.items():
    subs_by_fam.setdefault(fam, []).append(sid)

# 1. subgenre -> family  (PROBABILISTIC, not universal: only ~35% of subgenres
#    point at their family, so families are modest hubs — not 60-degree stars —
#    and many subgenres never touch a family at all).
for sid, fam in sub_of.items():
    if random.random() < 0.35:
        add_edge(family_ids[fam], sid, random.uniform(0.6, 1.0), "family-sub")

# 2. family <-> family fusion  (only 3 bridges — far too few to connect the
#    whole graph; most families stay in separate components).
for _ in range(3):
    a, b = random.sample(fam_list, 2)
    add_edge(family_ids[a], family_ids[b], random.uniform(0.3, 0.6), "family-fusion")

# 3. subgenre <-> sibling  (sparse: ~22% link to ONE sibling — this, not the
#    family, is what gives many genres their single "connected to 1-2 others"
#    relationship; the rest are leaves or isolated).
for fam, sids in subs_by_fam.items():
    if len(sids) < 2:
        continue
    for sid in sids:
        if random.random() < 0.22:
            add_edge(sid, random.choice(sids), random.uniform(0.3, 0.6), "sibling")

# 4. subgenre <-> cross-family fusion  (rare — ~3% get a single cross link).
all_subs = list(sub_of.keys())
for sid in all_subs:
    if random.random() < 0.03:
        tgt = random.choice(all_subs)
        if sub_of[tgt] != sub_of[sid]:
            add_edge(sid, tgt, random.uniform(0.15, 0.4), "cross-fusion")

# 5. tag <-> genre  (most tags touch only 1–3 genres; ~15% touch none at all
#    and stay isolated; a tiny minority are broader — never dozens).
genre_nodes = [n for n in nodes if n.startswith("g:")]
for tid, facet in tag_ids:
    roll = random.random()
    if roll < 0.15:           # isolated tag — no genre link
        k = 0
    elif roll < 0.85:         # the long tail: 1–3 genres
        k = random.randint(1, 3)
    elif roll < 0.97:         # moderately used
        k = random.randint(4, 7)
    else:                     # a few broader tags
        k = random.randint(8, 14)
    for tgt in random.sample(genre_nodes, k=min(k, len(genre_nodes))):
        add_edge(tid, tgt, random.uniform(0.1, 0.5), "tag-genre")

# 6. tag <-> tag co-occurrence  (rare — ~4% get one).
tag_only = [t for t, _ in tag_ids]
for tid, facet in tag_ids:
    if random.random() < 0.04:
        add_edge(tid, random.choice(tag_only),
                 random.uniform(0.1, 0.3), "tag-tag")

# 7. noise — a handful of weak long-range links (the odd honest crossing; not
#    enough to meaningfully connect the components).
all_ids = list(nodes.keys())
for _ in range(8):
    a, b = random.sample(all_ids, 2)
    add_edge(a, b, random.uniform(0.05, 0.15), "noise")

# Deduplicate undirected edges, keep max weight
dedup = {}
for e in edges:
    key = tuple(sorted((e["a"], e["b"])))
    if key not in dedup or e["weight"] > dedup[key]["weight"]:
        dedup[key] = e
edges = list(dedup.values())

# --------------------------------------------------------------------------
# Emit
# --------------------------------------------------------------------------

degree = {}
for e in edges:
    degree[e["a"]] = degree.get(e["a"], 0) + 1
    degree[e["b"]] = degree.get(e["b"], 0) + 1
max_deg_id = max(degree, key=degree.get)

doc = {
    "version": 1,
    "generatedBy": f"corpus/generate_corpus.py (seed={SEED})",
    "stats": {
        "nodes": len(nodes),
        "edges": len(edges),
        "genres": sum(1 for n in nodes.values() if n["kind"] == "genre"),
        "tags": sum(1 for n in nodes.values() if n["kind"] == "tag"),
        "maxDegree": degree[max_deg_id],
        "maxDegreeNode": nodes[max_deg_id]["label"],
        "avgDegree": round(2 * len(edges) / len(nodes), 2),
    },
    "nodes": list(nodes.values()),
    "edges": edges,
}

out = os.path.join(os.path.dirname(__file__), "genres.json")
with open(out, "w") as f:
    json.dump(doc, f, indent=1)

print(json.dumps(doc["stats"], indent=2))
print(f"\nwrote {out}")
