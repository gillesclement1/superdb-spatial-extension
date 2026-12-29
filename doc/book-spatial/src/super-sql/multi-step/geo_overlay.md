# geo_overlay

*Multi-step operation (a driver script)*

Polygon overlay: the intersection, difference, union and symmetric difference of two layers, built as polygons

## Synopsis

```
sh scripts/geo-overlay.sh intersection | difference | union | symdifference  A  B  OUTPUT
```
```
input A, B:  {fid: int64, geometry: Polygon | MultiPolygon}   (degrees; B may be -, no layer)
output:      intersection    {a: int64, b: int64, geometry: MultiPolygon}   a ∩ b, every pair that meets
             difference      {a: int64, geometry: MultiPolygon}             a − (union of B), every a
             union           {geometry: MultiPolygon}                       union of A and B, dissolved
             symdifference   {geometry: MultiPolygon}                       (union of A) xor (union of B)
             invalid rows    {a: int64, geometry: error} ({b: …} for B)    after the results
```

A geometry that is not a valid Polygon or MultiPolygon (null or absent, another kind, not a geometry, an error stored in a
typed layer) is left out of the overlay and gives its row, the error as its geometry, after the results (those of
A, then those of B, by fid).  A side left without a polygon gives the result of the other side alone: nothing for an
intersection, A for a difference, the union of the other side for a union.

Library: `geo-overlay.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-area.spq` and `geo-build.spq`), and the driver
`scripts/geo-overlay.sh`, which runs its steps on a throwaway database, then [geo_build](geo_build.md) for the
rings.  Equivalents: PostGIS `ST_Intersection`, `ST_Difference`, `ST_Union` (and its aggregate), `ST_SymDifference`.

## Description

The four operations are the same machine with a different last rule.  Everything is SuperSQL: no native function,
no GEOS, and every step is a query over whole layers (no loop over polygons, no recursive function); they run on
the experimental SuperDB engine (see [Installation](../../getting-started/install.md)).

**Why it is hard.**  Coordinates are integers on a grid of 1e-7 degree (about 1 cm): this is what makes every test
exact.  But the point where two edges cross rarely falls on the grid, and rounding it moves both edges a little.
Two pieces of boundary that should coincide and cancel then miss each other by a centimetre, and the rings go
wrong.  On real layers, rounding alone gives empty pairs and invalid polygons.

**Snap rounding** (Hobby 1999, what GEOS does).  Every vertex and every rounded crossing is a *hot pixel*, the unit
square around a grid point.  Every segment that goes through a hot pixel is bent through its centre.  After that, two
segments meet only at shared ends, or coincide exactly.  The square is half-open (its left and bottom edges only,
Guibas and Marimont 1995), so that each point is in exactly one pixel: with closed squares, a diagonal of a grid cell
went through the four pixels of the cell, two of them at the same place along it, and the two diagonals of one cell
still crossed after snapping.

**Classification by sides.**  For each distinct snapped segment and each polygon X near it:
- *right*: the winding number of X on the segment's right, found by moving the midpoint an infinitely small step to
  the right (the symbolic perturbation of [spatial.intersection_area](../operators/geo_intersection_area.md)) and
  counting X's edges that cross the ray from there, +1 going up and −1 going down;
- *left*: right plus the net count of X's own pieces along the segment (+1 in the same direction, −1 reversed).

X is there when its number is above 0: for a valid polygon the numbers are 0 and 1.  Winding numbers and not the
parity of the crossings, because only they make *left = right + net* true on every input: each face then has one
value, and the boundary of the result is always closed, even for a polygon whose rings cross or overlap (with parity,
a hole outside its shell made an open boundary).

A spike of no width, which rounding makes of the slivers that clipping leaves behind, gives two opposite pieces: a
net count of 0, the same on both sides, and the spike disappears.  A segment is on the boundary of a result when the
result differs on its two sides, for instance `(left(a) and left(b)) != (right(a) and right(b))` for an intersection; it
goes in the direction that leaves the result on its left.  [geo_build](geo_build.md) turns these segments into
rings, then polygons with their holes.

**Steps**, each one a query that loads a table:

| Step | Operator | Table |
|---|---|---|
| segments of both layers, interior on the left | `spatial.overlay_segments` | `geo_oseg` |
| their cells on the grid of `geo-rel.spq` | `spatial.overlay_cells` | `geo_ocell` |
| hot pixels: the ends, and the crossings of segments sharing a cell | `spatial.overlay_hot` | `geo_ohot` |
| each segment cut at the hot pixels it goes through | `spatial.overlay_pieces` | `geo_opiece` |
| distinct segments, net counts | `spatial.overlay_distinct`, `spatial.overlay_net` | `geo_odseg`, `geo_onet` |
| the pieces as edges, for locating points | `spatial.overlay_edges \| spatial._geo_bands`, `\| spatial._geo_edge_boxes` | `geo_bands`, `geo_boxes` |
| the side of each nearby polygon, per layer | `spatial.overlay_sides 'a'`, `'b'` | `geo_oside` |
| both sides of each polygon | `spatial.overlay_classify` | `geo_oclass` |
| the result's boundary | `spatial.overlay_intersection`, `_difference`, `_union`, `_symdifference` | (output) |

Pairs come from the grid cells (an equality join), never from a cross join, which would hold every pair of
polygons in memory at once.

Checked against GEOS on real layers, the four operations give valid polygons whose areas agree with those of GEOS
to a few square metres over hundreds of square kilometres.  The gaps are slivers of 1e-7 degree that GEOS and
snap rounding settle differently.

Differences from PostGIS:
- the result is on the 1e-7 degree grid, and every vertex of the inputs that lies on the result's boundary is kept
  (a straight boundary may keep the vertices where a neighbour met it);
- `ST_Intersection` of two polygons that only touch returns their common line or point; here such a pair gets no row
  (polygons only);
- `ST_Union` here is the union of everything, as the aggregate `ST_Union(geometry)`; for one union per group, run it
  per group;
- an empty result gets no row (PostGIS returns an empty geometry).

## Examples

---

Two neighbouring squares in A, and a square of B over their common side:

```mdtest-input a.json
{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.002,0],[0.002,0.002],[0,0.002],[0,0]]]}}
{"fid":2,"geometry":{"type":"Polygon","coordinates":[[[0.002,0],[0.004,0],[0.004,0.002],[0.002,0.002],[0.002,0]]]}}
```
```mdtest-input b.json
{"fid":7,"geometry":{"type":"Polygon","coordinates":[[[0.001,0.001],[0.003,0.001],[0.003,0.003],[0.001,0.003],[0.001,0.001]]]}}
```

The intersection, one polygon per pair:

```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh intersection ~/a.json ~/b.json ~/i.bsup 2> /dev/null
super -s -c "values {a, b, ring:geometry.coordinates[0][0]}" ~/i.bsup
```
```mdtest-output
{a:1,b:7,ring:[[0.001,0.001],[0.002,0.001],[0.002,0.002],[0.001,0.002],[0.001,0.001]]}
{a:2,b:7,ring:[[0.002,0.001],[0.003,0.001],[0.003,0.002],[0.002,0.002],[0.002,0.001]]}
```

Each row is the quarter of B over one square of A; the two share the side x = 0.002, since each pair is built on
its own and nothing dissolves them.  The top half of B meets no polygon of A, so it is in no row.

---

What is left of each square of A:

```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh difference ~/a.json ~/b.json ~/d.bsup 2> /dev/null
super -s -c "values {a, ring:geometry.coordinates[0][0]}" ~/d.bsup
```
```mdtest-output
{a:1,ring:[[0.,0.],[0.002,0.],[0.002,0.001],[0.001,0.001],[0.001,0.002],[0.,0.002],[0.,0.]]}
{a:2,ring:[[0.002,0.],[0.004,0.],[0.004,0.002],[0.003,0.002],[0.003,0.001],[0.002,0.001],[0.002,0.]]}
```

---

The union of A alone (B is `-`): the two squares dissolve into a rectangle, the common side gone but its ends kept:

```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh union ~/a.json - ~/u.bsup 2> /dev/null
super -s -c "values geometry.coordinates" ~/u.bsup
```
```mdtest-output
[[[[0.,0.],[0.002,0.],[0.004,0.],[0.004,0.002],[0.002,0.002],[0.,0.002],[0.,0.]]]]
```

---

The symmetric difference: the top of B, and A without B (two polygons):

```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh symdifference ~/a.json ~/b.json ~/x.bsup 2> /dev/null
super -s -c "unnest geometry.coordinates | values len(this[0]) - 1" ~/x.bsup
```
```mdtest-output
10
5
```

The counts are the vertices of each polygon.  A without B is a U of 8 corners, plus the end (0.002, 0) of A's
common side and the point (0.002, 0.001) where that side met B; the top of B has 4 corners plus (0.002, 0.002).
The two polygons touch at (0.001, 0.002) and (0.003, 0.002) only.

---

An invalid input: polygon 2 has a hole (the triangle of polygon 1) outside its shell.  The winding number of polygon
2 inside the triangle is −1, so the triangle is not part of it, as in GEOS, and the symmetric difference with a large
square comes out closed: the square with two holes, and the triangle, left by the hole of polygon 1:

```mdtest-input h.json
{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.004,0],[0.004,0.004],[0,0.004],[0,0]],[[0.001,0.001],[0.002,0.003],[0.003,0.001],[0.001,0.001]]]}}
{"fid":2,"geometry":{"type":"Polygon","coordinates":[[[0.005,0],[0.006,0],[0.006,0.001],[0.005,0.001],[0.005,0]],[[0.001,0.001],[0.002,0.003],[0.003,0.001],[0.001,0.001]]]}}
```
```mdtest-input k.json
{"fid":9,"geometry":{"type":"Polygon","coordinates":[[[-0.001,-0.001],[0.007,-0.001],[0.007,0.005],[-0.001,0.005],[-0.001,-0.001]]]}}
```
```mdtest-command dir=lib
sh ../scripts/geo-overlay.sh symdifference ~/h.json ~/k.json ~/hk.bsup 2> /dev/null
super -s -c "unnest geometry.coordinates | values [unnest this | values len(this) - 1]" ~/hk.bsup
```
```mdtest-output
[4,4,4]
[3]
```

## Common uses

![Map of Estrie: the protected areas cut by the municipal limits, coloured by designation (national parks, private-land conservation, other designations); Kingsbury 52 %, Orford 40 % and Stornoway 25 % protected](../../images/maps/protected-areas-estrie.svg)

<small>Data: Registre des aires protégées et des AMCE au Québec, Ministère de l'Environnement, de la Lutte contre les changements climatiques, de la Protection de la biodiversité, de la Faune et des Parcs (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: geometry and designation only.</small><br>
<small>Boundaries: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small><br>
<small>Hydrography: Géobase du réseau hydrographique du Québec (GRHQ), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small>

In Estrie, 485 km² of 12 766 km² are protected (3.8 %), most of it in two national parks (Mont-Orford and
Mont-Mégantic) and in a scatter of small private-land reserves in the west; Orford is 40 % protected, and tiny
Kingsbury 52 %.  The protected areas overlap (a park can also be a wildlife habitat), so the share of a municipality
comes from the union of the areas, cut by the municipality: two overlays.  The map draws a third one, the areas cut
by the municipalities, so that each piece keeps the designation of its area.

The share of three municipalities, on the extracts of `data/`:

```mdtest-command dir=lib
super -o ~/ap.bsup -c "values {fid, geometry}" ../../../../data/aires-protegees/estrie.jsonl
super -o ~/m.bsup -c "where name in ['Kingsbury', 'Orford', 'Stornoway'] | values {fid, geometry}" ../../../../data/sda/estrie.jsonl
sh ../scripts/geo-overlay.sh union ~/ap.bsup - ~/u.bsup 2> /dev/null
super -o ~/u1.bsup -c "values {fid:1, geometry}" ~/u.bsup
sh ../scripts/geo-overlay.sh intersection ~/m.bsup ~/u1.bsup ~/mu.bsup 2> /dev/null
super -s -c "import spatial
  from '$HOME/mu.bsup' | values {...this, side:'p'}
  | join (from '../../../../data/sda/estrie.jsonl') as {p, m} on p.a == m.fid
  | values {name:m.name, km2:round(spatial.area(p.geometry) / 1e5) / 10,
            share:round(spatial.area(p.geometry) / spatial.area(m.geometry) * 1000) / 10}
  | sort -r share"
```
```mdtest-output
{name:"Kingsbury",km2:3.7,share:52.5}
{name:"Orford",km2:58.8,share:39.6}
{name:"Stornoway",km2:46.8,share:25.4}
```

The map is drawn by [`scripts/maps/overlay-protected.sh`](../../scripts/maps/overlay-protected.sh) (`sh
doc/book-spatial/src/scripts/maps/overlay-protected.sh data map.svg` at the root of the repository, about 7 s), from
the extracts that [`scripts/maps/fetch-geometry.sh`](../../scripts/maps/fetch-geometry.sh) writes to `data/`.
