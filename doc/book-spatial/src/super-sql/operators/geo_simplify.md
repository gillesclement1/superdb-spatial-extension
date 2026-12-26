# geo_simplify

*Operator*

Douglas-Peucker simplification of lines, and of polygon layers whose shared boundaries stay shared

## Synopsis

```
geo_dp_start
geo_dp_round <tol>, <metres>
geo_dp_vertices
geo_dp_degrees
geo_dp_chains
geo_dp_kept_points
geo_dp_rebuild
geo_dp_segments
geo_dp_cells <offs>
geo_dp_conflicts
geo_dp_loops
geo_dp_swallow <offs>
```
```
geo_dp_start   input:  {c: int64, fr: int64, coordinates: [[float64, float64]]}   (a chain)
               output: state rows {c, k, u, v, s, e, su, sv, eu, ev, fr, keep, drop}
geo_dp_round   input:  state rows with keep and drop false
               output: the next state rows, the newly kept vertices (keep), the dropped ones (drop)
```

Library: `geo-simplify.spq` (after `geo-types.spq` and `geo-rel.spq`).  PostGIS
equivalents: `ST_Simplify(geom, tolerance)` for lines, `ST_SimplifyPreserveTopology` and
`ST_CoverageSimplify` for polygon layers.

## Description

### Lines: rounds instead of recursion

Douglas-Peucker keeps the two ends of a line, then the vertex farthest from the segment between them if it is
farther than the tolerance, and starts again on each half.  SuperSQL functions may be recursive, but only over
values: a whole layer would have to sit in one array, which is slow at this scale.  So each level of the
recursion is a *round*, one query on a state table:
- `geo_dp_start` turns each chain `{c, fr, coordinates}` into one row per vertex, with the segment `[s, e]` it lies
  inside (the whole chain at first); the two ends come out with `keep` true;
- `geo_dp_round <tol>, <metres>` measures each vertex's distance to its segment (the formula and order of GEOS
  `Distance::pointToSegment`), takes for each segment the farthest vertex (the first one on ties, as GEOS), and
  splits the segment there when the distance exceeds `<tol>` (or when `fr`, the number of forced splits left, is
  positive).  Otherwise it drops the segment's vertices (`drop` true, with the segment that replaces them).

The rounds stop when a round has no input left ("empty transaction"): as many rounds as the depth of GEOS's
recursion.  The kept vertices are the `keep` rows of all the rounds.  `<tol>` is in degrees, or in metres when
`<metres>` is true (the distance is then measured in a local frame scaled by the WGS 84 radii of curvature at the
vertex).  The kept vertices are those of GDAL's `ST_Simplify` (GEOS).

### Polygon layers: each shared boundary simplified once

Simplifying each polygon on its own opens gaps and overlaps between neighbours.  Here the layer is cut into
*chains*, simplified once each:
- `geo_dp_vertices` lists the vertices of every ring on the 1e-7 degree grid (repeated vertices dropped; a null or
  empty geometry gives none, a value that is not a valid geometry, or another kind, an error row `{message, on}`:
  `geo_dp_degrees` and `geo_dp_chains` leave it out, as the join of the chains below does
  (`where not is_error(this)`), and `geo_dp_rebuild` gives it back as it is, after the polygons);
- `geo_dp_degrees` counts the distinct neighbours of each point over the whole layer: a point with other than 2
  neighbours is a *node* (where three polygons meet, or where a shared boundary ends);
- `geo_dp_chains` cuts the rings at the nodes, and keeps each chain once, in a canonical direction; a ring without
  nodes is one closed chain.  Forced splits (`fr`) keep small rings from collapsing;
- the chains go through the rounds;
- `geo_dp_kept_points` gives the points kept by their chain (the nodes always are), and `geo_dp_rebuild` filters
  the vertices of every polygon to those points, so two neighbours keep exactly the same vertices on their shared
  boundary.  It builds its MultiPolygons from these numbers, so it gives the typed form, as the constructors (see
  [What the constructors return](../../migration-2.0.md#what-the-constructors-return)).

Simplified segments can still cross one another, or swallow a small ring.  The repair operators find them:
- `geo_dp_segments` and `geo_dp_cells <offs>` put every simplified segment in square cells, and
  `geo_dp_conflicts` gives the segments that cross or touch another one elsewhere than at a shared end (exact
  `int64` orientation tests, a self join of the table `geo_dp_cel`);
- `geo_dp_loops` and `geo_dp_swallow <offs>` give the segments whose dropped part, closed by the segment, encloses
  the start of another chain.

The vertices dropped by those segments go back to the rounds with one forced split and the tolerance divided by 4,
up to five times; then the segments are kept whole.  `<offs>` is the array `[0, 1, …, 4095]`.  There is
no script for the whole recipe: the examples below run its steps from the shell (the tables, the rounds, the
rebuild and the checks), and the caller repeats the rounds and the repairs.

Differences from PostGIS:
- the rounds are queries driven by a shell loop, not one function call;
- coordinates must be `float64`: with integer coordinates (a GeoJSON file where a coordinate is written `4`
  instead of `4.0`), the distance formula divides integers and the result is wrong.  Cast them first, or write
  them as decimals;
- the polygon version is closest to `ST_CoverageSimplify` (shared boundaries simplified once), with the
  Douglas-Peucker criterion.  Shared boundaries are simplified once, so neighbours keep no gap and no overlap; the
  repair loop removes the crossings it finds, and a chain still in conflict after five passes is kept whole.  This
  is not a proof of validity: check the result with [geo_validate](geo_validate.md).

## Examples

---

A line of ten vertices, simplified with a tolerance of 0.5:

```mdtest-input line.json
{"c":1,"fr":0,"coordinates":[[0.0,0.0],[1.0,0.1],[2.0,-0.1],[3.0,5.0],[4.0,6.0],[5.0,7.0],[6.0,8.1],[7.0,9.0],[8.0,9.0],[9.0,9.0]]}
```

```mdtest-command dir=lib
super db init -q ~/lake
super db -attach ~/lake create -q -orderby c st0
super -I geo-simplify.spq -o ~/st0.bsup -c "geo_dp_start" ~/line.json
super db -attach ~/lake load -q -use st0 ~/st0.bsup
r=0
while :; do
  n=$((r + 1))
  super db -attach ~/lake create -q -orderby c st$n
  super db -attach ~/lake -I geo-simplify.spq -o /dev/null -c "
    from st$r | where not keep and not drop | geo_dp_round 0.5, false | load st$n" 2>/dev/null || break
  r=$n
done
echo "rounds: $r"
super db -attach ~/lake -s -c "fork $(for i in $(seq 0 $r); do printf '(from st%d | where keep) ' $i; done)
  | values {k, u, v} | sort k"
```
```mdtest-output
rounds: 4
{k:0,u:0.,v:0.}
{k:2,u:2.,v:-0.1}
{k:3,u:3.,v:5.}
{k:7,u:7.,v:9.}
{k:9,u:9.,v:9.}
```

The collinear vertices 4, 5 and 6 (within 0.07 of the line) and vertices 1 and 8 are dropped.

---

Two polygons sharing a wavy boundary, simplified with a tolerance of 0.1:

```mdtest-input two.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[0.0,0.0],[1.0,0.02],[2.0,-0.02],[3.0,0.01],[4.0,0.0],[4.0,4.0],[2.0,4.05],[0.0,4.0],[0.0,0.0]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[0.0,0.0],[0.0,-4.0],[4.0,-4.0],[4.0,0.0],[3.0,0.01],[2.0,-0.02],[1.0,0.02],[0.0,0.0]]]]}}
```

The chains: the shared boundary (from node (0, 0) to node (4, 0)), and the rest of each ring.

```mdtest-command dir=lib
I="-I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-simplify.spq"
super db init -q ~/lakep
for t in "fid geo_dp_v" "fid geo_dp_deg" "fid geo_dp_ch" "c geo_dp_keep" "fid geo_dp_pts" "c geo_dp_drop" \
         "c geo_dp_lp" "key geo_dp_cel" "c st0"; do
  super db -attach ~/lakep create -q -orderby $t
done
super $I -o ~/v.bsup -c "values {fid, geometry} | geo_dp_vertices" ~/two.json
super db -attach ~/lakep load -q -use geo_dp_v ~/v.bsup
super db -attach ~/lakep $I -o /dev/null -c "from geo_dp_v | geo_dp_degrees | load geo_dp_deg"
super db -attach ~/lakep $I -o /dev/null -c "
  fork (from geo_dp_v | where not is_error(this)) (from geo_dp_deg)
  | join as {V, D} on V.X = D.X and V.Y = D.Y
  | values {...V, node:D.deg != 2}
  | geo_dp_chains | count {...this, c} | values {c, fr, ch} | load geo_dp_ch"
super db -attach ~/lakep -s -c "from geo_dp_ch | values {fr, chain:[unnest ch | values [x, y]]} | sort chain"
```
```mdtest-output
{fr:1,chain:[[0.,0.],[0.,-4.],[4.,-4.],[4.,0.]]}
{fr:1,chain:[[0.,0.],[0.,4.],[2.,4.05],[4.,4.],[4.,0.]]}
{fr:1,chain:[[0.,0.],[1.,0.02],[2.,-0.02],[3.,0.01],[4.,0.]]}
```

The shared boundary is one chain, although fid 2 walks it the other way (from (4, 0) to (0, 0)): the canonical
direction makes the two walks one.

The rounds on the chains, then the rebuilt polygons:

```mdtest-command dir=lib
I="-I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-simplify.spq"
super db -attach ~/lakep $I -o /dev/null -c "from geo_dp_ch | values {c, fr, coordinates:[unnest ch | values [x, y]]} | geo_dp_start | load st0"
r=0
while :; do
  n=$((r + 1))
  super db -attach ~/lakep create -q -orderby c st$n
  super db -attach ~/lakep $I -o /dev/null -c "from st$r | where not keep and not drop | geo_dp_round 0.1, false | load st$n" 2>/dev/null || break
  r=$n
done
super db -attach ~/lakep -o /dev/null -c "fork $(for i in $(seq 0 $r); do printf '(from st%d | where keep) ' $i; done) | values {c, k} | load geo_dp_keep"
super db -attach ~/lakep -o /dev/null -c "fork $(for i in $(seq 1 $r); do printf '(from st%d | where drop) ' $i; done)
  | values {c, s, e, k, u, v, su, sv, eu, ev} | load geo_dp_drop"
super db -attach ~/lakep $I -o /dev/null -c "geo_dp_kept_points | load geo_dp_pts"
super db -attach ~/lakep $I -s -c "geo_dp_rebuild"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type MultiPolygon={coordinates:[[[Position]]],bbox?:BBox,foreign?:super(all)}
{fid:1,geometry:{coordinates:[[[[0.,0.],[1.,0.02],[4.,0.],[4.,4.],[2.,4.05],[0.,4.],[0.,0.]]]]}::MultiPolygon}
{fid:2,geometry:{coordinates:[[[[0.,0.],[0.,-4.],[4.,-4.],[4.,0.],[1.,0.02],[0.,0.]]]]}::MultiPolygon}
```

Both polygons keep the same vertex (1, 0.02) on their shared boundary: no gap, no overlap.  It is kept by a
forced split (`fr` 1: the boundary is a chain between two nodes), as is (2, 4.05) on the north side.

---

The repair checks on the result: no segment crosses another, none swallows a ring.

```mdtest-command dir=lib
I="-I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-simplify.spq"
OFFS="[$(seq -s, -f %.0f 0 4095 | sed 's/,$//')]"
super db -attach ~/lakep $I -o /dev/null -c "geo_dp_segments | geo_dp_cells $OFFS | load geo_dp_cel"
super db -attach ~/lakep $I -o /dev/null -c "geo_dp_loops | load geo_dp_lp"
echo "crossings: $(super db -attach ~/lakep $I -f line -c 'geo_dp_conflicts | aggregate count()')"
echo "swallowed: $(super db -attach ~/lakep $I -f line -c "geo_dp_swallow $OFFS | aggregate count()")"
```
```mdtest-output
crossings: 0
swallowed: 0
```

## Common uses

![Three maps of the 73 municipalities of the lower Richelieu valley: the input, 5,839 vertices; simplified polygon by polygon at 500 m, where 265 segments of shared boundaries, in red, no longer match the neighbour's and open gaps and overlaps; simplified by geo_simplify at 500 m, 1,577 vertices, where every shared boundary stays shared](../../images/maps/simplify-richelieu.svg)

<small>Data: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: geometry, code and name only; generalised by the server and snapped to 1e-5°.</small>

**Simplify without breaking shared boundaries.**  Two neighbours share a boundary; simplified one at a time, each
keeps different vertices of it, and slivers open between them: gaps and overlaps.  `geo_simplify` cuts the layer
into chains and simplifies each shared chain once, so both neighbours keep the same vertices.  On the 73
municipalities of the lower Richelieu valley, at 100 m and 500 m, no segment of a shared boundary breaks; polygon by
polygon, 309 and 265 do, and the overlaps grow from 66 ha to 369 ha and 2,850 ha.  The worst Hausdorff distance
between a municipality and its outline stays at the tolerance either way.  The summary of the map's script:

```mdtest-command dir=lib
sh ../scripts/maps/simplify-richelieu.sh ../../../../data /dev/null 2>&1 >/dev/null
```
```mdtest-output
{mode:"input",polygons:73,vertices:5839,overlaps_ha:66.4,overlapping_pairs:121}
{mode:"recipe",tol:1,vertices:5823,worst_m:1.,broken:0,overlaps_ha:66.3,crossings:575,swallowed:0}
{mode:"naive",tol:100,vertices:2629,worst_m:100.,broken:309,overlaps_ha:368.9,crossings:13,swallowed:5}
{mode:"naive",tol:500,vertices:1099,worst_m:500.,broken:265,overlaps_ha:2850.4,crossings:10,swallowed:8}
{mode:"recipe",tol:100,vertices:2886,worst_m:100.,broken:0,overlaps_ha:80.4,crossings:219,swallowed:12}
{mode:"recipe",tol:500,vertices:1577,worst_m:499.,broken:0,overlaps_ha:64.2,crossings:114,swallowed:13}
```

How to read it:
- `broken`: the simplified segments that run along a boundary shared in the input and that the neighbour does not
  have; each opens a gap or an overlap.  The naive way moves the grid coordinates of each polygon apart before
  `geo_dp_degrees`, so that every ring is simplified alone, as `ST_Simplify` does;
- `overlaps_ha`: the area covered by two municipalities ([geo_intersection_area](geo_intersection_area.md) of the
  result against itself).  The input already overlaps, in 121 pairs, where the map service generalised neighbours
  separately; those boundaries are not shared vertex for vertex, so the recipe simplifies each side on its own
  there too;
- `crossings` and `swallowed`: the repair checks of the recipe.  At 1 m, where nearly nothing is simplified,
  `geo_dp_conflicts` already finds 575 segments that cross or touch another: they come from the overlaps of the
  input, not from the simplification.  The map shows the rounds and the rebuild, without the repair loop; the
  segments that swallow a ring (12 and 13) are what that loop simplifies again.  For the naive way the checks see
  each polygon alone.

The map is drawn by [`scripts/maps/simplify-richelieu.sh`](../../scripts/maps/simplify-richelieu.sh) (`sh
doc/book-spatial/src/scripts/maps/simplify-richelieu.sh data map.svg` at the root of the repository), from the
extract that [`scripts/maps/fetch-patterns.sh`](../../scripts/maps/fetch-patterns.sh) writes to `data/`.  For the
worst distance, see [st_hausdorffdistance](../functions/st_compare.md#st_hausdorffdistance).

## See also

- PostGIS [ST_Simplify](https://postgis.net/docs/ST_Simplify.html),
  [ST_CoverageSimplify](https://postgis.net/docs/ST_CoverageSimplify.html)
- D. Douglas, T. Peucker, *Algorithms for the reduction of the number of points required to represent a digitized
  line or its caricature*, The Canadian Cartographer 10 (1973)
