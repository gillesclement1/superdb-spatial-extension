# spatial.de9im_staged

*Operator*

DE-9IM matrix of every pair of polygons of two layers whose boxes meet, and
the predicates derived from it ([geo9_* functions](../functions/geo9_predicates.md))

## Synopsis

```
spatial.prepare_area
spatial.de9im_contacts <la>, <lb>
spatial.de9im_points <la>, <lb>
spatial.de9im_locate_points <layer>, <side>
spatial.de9im_nlocate_points <lb>
spatial.de9im_staged <la>, <lb>
spatial.de9im <la>, <lb>
```
```
output of spatial.de9im_staged and spatial.de9im: {a: int64, b: int64, im: string}
```

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-area.spq`, `geo-de9im.spq`.
PostGIS equivalents: `ST_Relate(geomA, geomB)`, and `ST_Intersects`,
`ST_Disjoint`, `ST_Touches`, `ST_Overlaps`, `ST_Equals`, `ST_Within`,
`ST_Contains`, `ST_Covers`, `ST_CoveredBy`, `ST_ContainsProperly`.

## Description

The [Dimensionally Extended 9-Intersection Model](https://en.wikipedia.org/wiki/DE-9IM)
describes how two geometries a and b meet.  It gives the dimension of the
intersection of the interior (I), boundary (B) and exterior (E) of a with
each of those of b.  This is a string of 9 characters, row by row
II IB IE BI BB BE EI EB EE, where each character is:
- `2` for an area;
- `1` for a line;
- `0` for points;
- `F` for an empty intersection.

`ST_Relate(a, b)` returns this string.  Every spatial predicate is a pattern
on it; for instance, two polygons touch when their interiors do not meet but
their boundaries do.

`spatial.de9im_staged <la>, <lb>` returns `{a, b, im}`: one row for each
polygon `a` of layer `<la>` and `b` of layer `<lb>` whose bounding boxes
meet, with `im` the matrix of the pair.  The [functions `geo9_*`](../functions/geo9_predicates.md) turn a
matrix into the predicates, with the semantics of PostGIS for two polygons.

The matrix is computed in stages, each a query that loads a table of the
current database, so that the memory of a stage is its own:
1. `spatial.prepare_area` prepares each layer: oriented edges, cells, bands,
   boxes.  This happens once per layer, possibly in batches of `fid`.
2. `spatial.de9im_contacts <la>, <lb>` finds the pairs of edges that cross or touch,
   and loads them into `de9im_contacts`.
3. `spatial.de9im_points` picks the points to locate for the pairs whose boundaries do
   not cross properly: the midpoint of each piece of an edge cut at the
   other polygon's vertices, and one vertex of each ring.  They go to
   `geo9_pts`.
4. `spatial.de9im_locate_points` locates these points in the other polygon.
   `spatial.de9im_nlocate_points` tells, for a piece lying on the other boundary,
   whether the two interiors are on the same side.  Both load `geo9_locs`.
5. `spatial.de9im_staged` assembles the matrices.

`spatial.de9im <la>, <lb>` computes the same matrices in one query once `de9im_contacts` is loaded (steps 3 to 5 at
once).  It is simpler, but all its branches run at the same time, so its memory peak is the sum of theirs, where by stages
it is the largest of them.

Differences from PostGIS:
- the pairs are produced in bulk for two whole layers, from a join on their
  boxes, rather than computed for one pair at a time.  Pairs whose boxes do
  not meet (matrix `FF2FF1212`) are not output;
- the matrix is exact: coordinates are rounded to 1e-7 degree, and every test
  is an orientation test on integers in `int64`.  No intersection point is
  ever constructed.  PostGIS (GEOS) computes in binary floating point.  On
  7,285 pairs of real polygons, two matrices differ in their BB cell: a
  vertex lies exactly on an edge in decimal, but not in binary;
- polygons only (`MultiPolygon`), and they should be valid;
- planar in longitude and latitude, as PostGIS `geometry`.

## Examples

---

One square a, and five polygons b:
- b1 overlaps a;
- b2 shares a side with a;
- b3 lies inside a;
- b4 is equal to a;
- b5 touches a at a corner.

```mdtest-input a.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,0],[2,2],[0,2],[0,0]]]]}}
```
```mdtest-input b.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[1,1],[3,1],[3,3],[1,3],[1,1]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[2,0],[4,0],[4,2],[2,2],[2,0]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[0.5,0.5],[1.5,0.5],[1.5,1.5],[0.5,1.5],[0.5,0.5]]]]}}
{"fid":4,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,0],[2,2],[0,2],[0,0]]]]}}
{"fid":5,"geometry":{"type":"MultiPolygon","coordinates":[[[[2,2],[3,2],[3,3],[2,3],[2,2]]]]}}
```

The stages, with the layers loaded as tables `la` and `lb`:

```mdtest-command dir=lib
super db init -q ~/lake9
for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a de9im_contacts" \
         "a geo9_pts" "a geo9_locs" "fid la" "fid lb"; do
  super db -attach ~/lake9 create -q -orderby $t
done
super db -attach ~/lake9 load -q -use la ~/a.json
super db -attach ~/lake9 load -q -use lb ~/b.json
for l in la lb; do
  super db -attach ~/lake9 -o /dev/null -c "import spatial from $l | values {layer:'$l', fid, geometry} | spatial.prepare_area"
done
super db -attach ~/lake9 -o /dev/null -c "import spatial spatial.de9im_contacts 'la', 'lb' | load de9im_contacts"
super db -attach ~/lake9 -o /dev/null -c "import spatial spatial.de9im_points 'la', 'lb' | load geo9_pts"
super db -attach ~/lake9 -o /dev/null -c "import spatial spatial.de9im_locate_points 'lb', 0 | load geo9_locs"
super db -attach ~/lake9 -o /dev/null -c "import spatial spatial.de9im_locate_points 'la', 1 | load geo9_locs"
super db -attach ~/lake9 -o /dev/null -c "import spatial spatial.de9im_nlocate_points 'lb' | load geo9_locs"
super db -attach ~/lake9 -s -c "import spatial spatial.de9im_staged 'la', 'lb' | sort b"
```
```mdtest-output
{a:1,b:1,im:"212101212"}
{a:1,b:2,im:"FF2F11212"}
{a:1,b:3,im:"212FF1FF2"}
{a:1,b:4,im:"2FFF1FFF2"}
{a:1,b:5,im:"FF2F01212"}
```

These are the matrices that PostGIS returns with `ST_Relate(a, b)`.

b2 and b5 differ only in the BB cell: 1 for the shared side, 0 for the shared corner.  Contacts are judged after
rounding to 1e-7 degree: b5 moved 4e-8 degree away from the corner still gets `FF2F01212`, where GEOS, in floating
point, gives `FF2FF1212` (disjoint).

The same matrices in one query, with `spatial.de9im`:

```mdtest-command dir=lib
super db -attach ~/lake9 -s -c "import spatial spatial.de9im 'la', 'lb' | sort b"
```
```mdtest-output
{a:1,b:1,im:"212101212"}
{a:1,b:2,im:"FF2F11212"}
{a:1,b:3,im:"212FF1FF2"}
{a:1,b:4,im:"2FFF1FFF2"}
{a:1,b:5,im:"FF2F01212"}
```

---

Pipe syntax: the predicates from the matrices.

```mdtest-command dir=lib
super db -attach ~/lake9 -s -c "import spatial
  spatial.de9im_staged 'la', 'lb'
  | sort b
  | values {b, touches:spatial.im_touches(im), overlaps:spatial.im_overlaps(im),
            contains:spatial.im_contains(im), equals:spatial.im_equals(im)}"
```
```mdtest-output
{b:1,touches:false,overlaps:true,contains:false,equals:false}
{b:2,touches:true,overlaps:false,contains:false,equals:false}
{b:3,touches:false,overlaps:false,contains:true,equals:false}
{b:4,touches:false,overlaps:false,contains:true,equals:true}
{b:5,touches:true,overlaps:false,contains:false,equals:false}
```

b3 and b4 are both contained; `spatial.im_containsproperly` tells them apart: true for b3, false for b4, whose boundary lies on
a's.

---

SQL: the pairs where a contains b.  As in PostGIS, a polygon contains an
equal polygon.

```mdtest-command dir=lib
super db -attach ~/lake9 -s -c "import spatial
  SELECT a, b, im
  FROM (spatial.de9im_staged 'la', 'lb')
  WHERE spatial.im_contains(im)
  ORDER BY b"
```
```mdtest-output
{a:1,b:3,im:"212FF1FF2"}
{a:1,b:4,im:"2FFF1FFF2"}
```

## Common uses

*Speed at scale: [Joins and relations](../../benchmarks.md#joins-and-relations) in Benchmarks.*

Two regional county municipalities (MRC) north of Québec City and five protected or recreation areas, all drawn
as rough rectangles: the national park straddles the two MRC, Mont-Sainte-Anne lies inside La Côte-de-Beaupré,
Duchesnay crosses the western limit of La Jacques-Cartier, the Montmorency falls are outside both, and the
Plage-Jacques-Cartier park touches La Jacques-Cartier along its southern limit.

```mdtest-input mrc.json
{"fid":10,"name":"La Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.6,46.85],[-71.25,46.85],[-71.25,47.3],[-71.6,47.3],[-71.6,46.85]]]]}}
{"fid":11,"name":"La Côte-de-Beaupré","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.9],[-70.6,46.9],[-70.6,47.4],[-71.25,47.4],[-71.25,46.9]]]]}}
```
```mdtest-input aires.json
{"fid":1,"name":"Parc national de la Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.55,47.05],[-71.1,47.05],[-71.1,47.25],[-71.55,47.25],[-71.55,47.05]]]]}}
{"fid":2,"name":"Mont-Sainte-Anne","geometry":{"type":"MultiPolygon","coordinates":[[[[-70.95,47.05],[-70.85,47.05],[-70.85,47.12],[-70.95,47.12],[-70.95,47.05]]]]}}
{"fid":3,"name":"Station touristique Duchesnay","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.68,46.86],[-71.58,46.86],[-71.58,46.89],[-71.68,46.89],[-71.68,46.86]]]]}}
{"fid":4,"name":"Parc de la Chute-Montmorency","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.16,46.88],[-71.14,46.88],[-71.14,46.895],[-71.16,46.895],[-71.16,46.88]]]]}}
{"fid":5,"name":"Parc de la Plage-Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.45,46.82],[-71.4,46.82],[-71.4,46.85],[-71.45,46.85],[-71.45,46.82]]]]}}
```

The stages, in a database of their own (`geo9_pts` and `geo9_locs` hold the points of one pair of layers at a time):

```mdtest-command dir=lib
super db init -q ~/lakeq
for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a de9im_contacts" \
         "a geo9_pts" "a geo9_locs" "fid mrc" "fid aires"; do
  super db -attach ~/lakeq create -q -orderby $t
done
for l in mrc aires; do
  super db -attach ~/lakeq load -q -use $l ~/$l.json
  super db -attach ~/lakeq -o /dev/null -c "import spatial from $l | values {layer:'$l', fid, geometry} | spatial.prepare_area"
done
super db -attach ~/lakeq -o /dev/null -c "import spatial spatial.de9im_contacts 'aires', 'mrc' | load de9im_contacts"
super db -attach ~/lakeq -o /dev/null -c "import spatial spatial.de9im_points 'aires', 'mrc' | load geo9_pts"
super db -attach ~/lakeq -o /dev/null -c "import spatial spatial.de9im_locate_points 'mrc', 0 | load geo9_locs"
super db -attach ~/lakeq -o /dev/null -c "import spatial spatial.de9im_locate_points 'aires', 1 | load geo9_locs"
super db -attach ~/lakeq -s -c "from de9im_contacts | count()"
```
```mdtest-output
9
```

The step `spatial.de9im_nlocate_points 'mrc'` gives no row for these layers, and loading nothing is an error ("empty
transaction"): it is left out here.  Run it, and load its rows, when it gives some.

---

**How does each protected area relate to each MRC?**  The matrix, and the name of the relation:

```mdtest-command dir=lib
super db -attach ~/lakeq -s -c "import spatial
  spatial.de9im_staged 'aires', 'mrc'
  | values {area:a, mrc:b, im, relation:spatial.im_within(im) ? 'within' : spatial.im_overlaps(im) ? 'overlaps' : spatial.im_touches(im) ? 'touches' : 'disjoint'}
  | sort area, mrc"
```
```mdtest-output
{area:1,mrc:10,im:"212101212",relation:"overlaps"}
{area:1,mrc:11,im:"212101212",relation:"overlaps"}
{area:2,mrc:11,im:"2FF1FF212",relation:"within"}
{area:3,mrc:10,im:"212101212",relation:"overlaps"}
{area:5,mrc:10,im:"FF2F11212",relation:"touches"}
```

Unlike [spatial.relate](geo_relate.md), the matrix tells a shared boundary (touches) from a shared surface (overlaps).  Mont-Sainte-Anne and La Jacques-Cartier, whose boxes do not meet, have no row.

---

**Protected areas that only touch an MRC**, to list the parks along its limit (SQL, with `spatial.de9im` in one query):

```mdtest-command dir=lib
super db -attach ~/lakeq -s -c "import spatial
  SELECT a, b FROM (spatial.de9im 'aires', 'mrc') WHERE spatial.im_touches(im)"
```
```mdtest-output
{a:5,b:10}
```

## See also

- PostGIS [ST_Relate](https://postgis.net/docs/ST_Relate.html),
  [ST_Touches](https://postgis.net/docs/ST_Touches.html),
  [ST_Overlaps](https://postgis.net/docs/ST_Overlaps.html),
  [ST_Contains](https://postgis.net/docs/ST_Contains.html)
- [spatial.locate](geo_locate.md), for points
