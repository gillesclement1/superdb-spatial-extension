# geo_build

*Multi-step operation (a driver script)*

Polygons from oriented segments: rings by pointer doubling, then holes given to their shell

## Synopsis

```
sh scripts/geo-build.sh [-dissolve] SEGMENTS OUTPUT
sh scripts/geo-build.sh -polygons POLYGONS OUTPUT
```
```
input SEGMENTS:  {g: any, x1: int64, y1: int64, x2: int64, y2: int64}   (1e-7 degree grid, interior on the left)
input POLYGONS:  {g: any, geometry: Polygon | MultiPolygon}              (degrees)
output:          {g, geometry: MultiPolygon}                             (degrees, one per g)
                 with -polygons, {g, geometry: error}, after the polygons, for a geometry null or absent, not
                 valid, empty or not a polygon
```

Library: `geo-build.spq` (with `geo-types.spq`, `geo.spq` and `geo-rel.spq`), and the driver `scripts/geo-build.sh`, which runs its
steps on a throwaway database.  It is the last stage of [geo_overlay](geo_overlay.md); there is no single PostGIS
equivalent (`ST_Polygonize`, `ST_BuildArea` and `ST_MakePolygon` come closest).

## Description

The segments are the boundary of the result, each one with the interior on its left: shells counterclockwise, holes
clockwise.  `g` names the result each segment belongs to; each `g` gives one MultiPolygon.  With `-dissolve`, a
segment and its exact reverse in the same `g` cancel out first: the common side of two neighbours disappears, and
the union of a coverage comes out.  With `-polygons`, the segments are those of the polygons themselves (a round
trip, for tests).

Following a ring point by point would be a loop; here each step is a query over all the segments at once:

1. **successor**: at the end of each segment, the next one starts.  Where several start at the same point (two rings
   meeting at a vertex), the one that turns most to the left is taken, so that each ring keeps its own interior;
2. **label**: every segment takes the smallest label of its successor and jumps to the successor's successor
   (*pointer doubling*), until nothing changes: each segment then knows the smallest id of its ring, after about
   log₂ of the ring's length rounds (20 for a million segments);
3. **pinches**: turning left follows the faces, so a hole that touches its shell (or another hole) at one vertex
   comes out as one ring that touches itself, which is not a valid ring.  Where a ring passes the same vertex k > 1
   times, each of its k incoming segments there takes instead the ring's own outgoing segment that turns most to the
   right: the ring is cut into k rings (a shell and a hole, or two holes), as GEOS gives them, and those rings are
   labelled again.  Rings that touch other rings are left alone: two shells that meet at a vertex stay two polygons;
4. **rank**: each ring is cut before its label, and the distance to the cut is summed by the same jumps;
5. **rings**: the points in rank order; the signed area (exact in integers) tells shells from holes;
6. **holes**: each hole goes to the smallest shell of the same `g` that holds one of its points
   ([spatial.locate](../operators/geo_locate.md)).

| Step | Operator | Table |
|---|---|---|
| segments, ids | `spatial.build_cancel` (with `-dissolve`), `spatial.build_segments` (with `-polygons`) | `geo_bseg` |
| successor | `spatial.build_succ` | `geo_bnode` |
| one round of labels, until no change | `spatial.build_lab_round` | `geo_bnode`, replaced |
| rings cut at their pinches, labelled again | `spatial.build_split`, `spatial.build_lab_round` | `geo_bnode`, replaced |
| cut, then one round of ranks, until no change | `spatial.build_cut`, `spatial.build_rank_round` | `geo_bnode`, replaced |
| rings | `spatial.build_rings` | `geo_brings` |
| holes to shells | `spatial.prepare_locate`, `spatial.locate` | `geo_bholes` |
| polygons | `spatial.build_polygons` | (output) |

A segment with no successor means an open boundary: an error in the segments, reported, not a gap to hide.  The
script also checks that every segment ends up in exactly one ring, and stops otherwise.

With `GEO_RECURSIVE=1` (a SuperDB build with `get()`), steps 2, 4 and 5 are one recursive query instead
(`geo-build-rec.spq`): each segment walks its ring until it meets a smaller key or comes back to itself (the leader),
and each leader walks its ring once more to collect its points.  Rings that pass a vertex more than once are cut by
the same `spatial.build_split`, and only their segments are walked again.  SuperDB stops a recursion at 10 000 calls of a
function, so the walks go by chunks of 2 000 steps, an outer call per chunk: rings of up to 20 million segments.  A
`g` whose successor graph is degenerate (a segment with two predecessors: rings that touch the wrong way, or a
boundary that is not a set of cycles) has no well-defined rings; the script gives its segments to the rounds, so that
both variants give the same output.

Regions dissolved from the boundaries of their member polygons come out valid, with the areas of the reference to
1e-12.

## Examples

---

Two squares that share a side, in one result `u` (coordinates on the 1e-7 degree grid).  Without `-dissolve`, the
common side is kept and the two squares stay apart:

```mdtest-input s.json
{"g":"u","x1":0,"y1":0,"x2":20000,"y2":0}
{"g":"u","x1":20000,"y1":0,"x2":20000,"y2":20000}
{"g":"u","x1":20000,"y1":20000,"x2":0,"y2":20000}
{"g":"u","x1":0,"y1":20000,"x2":0,"y2":0}
{"g":"u","x1":20000,"y1":0,"x2":40000,"y2":0}
{"g":"u","x1":40000,"y1":0,"x2":40000,"y2":20000}
{"g":"u","x1":40000,"y1":20000,"x2":20000,"y2":20000}
{"g":"u","x1":20000,"y1":20000,"x2":20000,"y2":0}
```

```mdtest-command dir=lib
sh ../scripts/geo-build.sh ~/s.json ~/s.bsup 2> /dev/null
super -s -c "values {g, polygons:len(geometry.coordinates)}" ~/s.bsup
```
```mdtest-output
{g:"u",polygons:2}
```

---

With `-dissolve`, the side and its reverse cancel out, and one rectangle is left:

```mdtest-command dir=lib
sh ../scripts/geo-build.sh -dissolve ~/s.json ~/d.bsup 2> /dev/null
super -s -c "values geometry.coordinates" ~/d.bsup
```
```mdtest-output
type Position=[float64]
[[[[0.,0.]::Position,[0.002,0.]::Position,[0.004,0.]::Position,[0.004,0.002]::Position,[0.002,0.002]::Position,[0.,0.002]::Position,[0.,0.]::Position]]]
```

The output is in degrees (20,000 grid units are 0.002 degree).  The ends of the cancelled side, (0.002, 0) and
(0.002, 0.002), stay as vertices: cancelling removes segments, it does not merge the collinear ones left on either
side.

---

A round trip: a square with a hole keeps its hole:

```mdtest-input p.json
{"g":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[0.004,0],[0.004,0.004],[0,0.004],[0,0]],[[0.001,0.001],[0.001,0.003],[0.003,0.003],[0.003,0.001],[0.001,0.001]]]}}
```

```mdtest-command dir=lib
sh ../scripts/geo-build.sh -polygons ~/p.json ~/p.bsup 2> /dev/null
super -s -c "values {polygons:len(geometry.coordinates), rings:len(geometry.coordinates[0])}" ~/p.bsup
```
```mdtest-output
{polygons:1,rings:2}
```

---

A hole that touches its shell at one vertex, and two holes that touch each other: each hole is a ring of its own, as
GEOS gives them (one ring that touched itself would not be valid).  Two squares that meet at a corner stay two
polygons:

```mdtest-input t.json
{"g":"hole-touches-shell","geometry":{"type":"Polygon","coordinates":[[[0,0],[0.002,0],[0.004,0],[0.004,0.004],[0,0.004],[0,0]],[[0.002,0],[0.001,0.002],[0.003,0.002],[0.002,0]]]}}
{"g":"holes-touch","geometry":{"type":"Polygon","coordinates":[[[0,0],[0.004,0],[0.004,0.004],[0,0.004],[0,0]],[[0.002,0.002],[0.001,0.001],[0.001,0.003],[0.002,0.002]],[[0.002,0.002],[0.003,0.003],[0.003,0.001],[0.002,0.002]]]}}
{"g":"shells-touch","geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[0.002,0],[0.002,0.002],[0,0.002],[0,0]]],[[[0.002,0.002],[0.004,0.002],[0.004,0.004],[0.002,0.004],[0.002,0.002]]]]}}
```

```mdtest-command dir=lib
sh ../scripts/geo-build.sh -polygons ~/t.json ~/t.bsup 2> /dev/null
super -s -c "sort g | values {g, rings:[unnest geometry.coordinates | values len(this)]}" ~/t.bsup
```
```mdtest-output
{g:"hole-touches-shell",rings:[2]}
{g:"holes-touch",rings:[3]}
{g:"shells-touch",rings:[1,1]}
```

---

Segments that all cancel out (a square and its reverse, with `-dissolve`), like an empty input, give an empty
output, not an error:

```mdtest-input c.json
{"g":"c","x1":0,"y1":0,"x2":20000,"y2":0}
{"g":"c","x1":20000,"y1":0,"x2":20000,"y2":20000}
{"g":"c","x1":20000,"y1":20000,"x2":0,"y2":0}
{"g":"c","x1":20000,"y1":0,"x2":0,"y2":0}
{"g":"c","x1":20000,"y1":20000,"x2":20000,"y2":0}
{"g":"c","x1":0,"y1":0,"x2":20000,"y2":20000}
```

```mdtest-command dir=lib
sh ../scripts/geo-build.sh -dissolve ~/c.json ~/c.bsup 2> /dev/null && echo "exit 0"
super -s -c "aggregate rows:=count()" ~/c.bsup
```
```mdtest-output
exit 0
{rows:0}
```
