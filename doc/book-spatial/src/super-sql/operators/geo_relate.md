# spatial.relate

*Operator*

whether polygon pairs of two layers intersect, and whether one lies within the other

## Synopsis

```
spatial.contacts <la>, <lb>
spatial.relate <la>, <lb>
```
```
spatial.contacts  output: {la: string, lb: string, a: int64, b: int64, x: bool, t: bool}   (to load into contacts)
spatial.relate    input:  {a: int64, b: int64}
              output: {a: int64, b: int64, intersects: bool, within: bool | null}
```

Library: `geo-rel.spq`.  PostGIS equivalents: `ST_Intersects(a, b)`, `ST_Within(a, b)` (that is,
`ST_Contains(b, a)`), for two polygons.

## At a Glance

| | |
|---|---|
| Units | none: `intersects` and `within` are bool |
| Coordinate assumption | longitude and latitude, rounded to 1e-7 degree; edges straight in longitude and latitude.  Transform a projected layer with [spatial.transform](../functions/st_transform.md) first |
| Edge cases | a ring lying entirely on the other polygon's boundary: `within` is null |
| Limitations | polygons only, which should be valid; not a DE-9IM matrix (for touches, overlaps and the matrix, [spatial.de9im_staged](geo_de9im.md)) |
| Related | [Relations](../../geospatial/relations.md), [spatial.locate](geo_locate.md) for points |

## Description

Both layers must first be prepared with [spatial.prepare](geo_prepare.md) (the five tables).

`spatial.contacts <la>, <lb>` finds, once for the two layers, the pairs of polygons whose boundaries meet: `x` is true
when two edges cross properly, `t` when they touch (a vertex on an edge, or edges along each other).  Its rows go
into the table `contacts`.

`spatial.relate <la>, <lb>` then turns pairs `{a, b}` (`fid` a of layer `<la>`, `fid` b of layer `<lb>`), usually those
whose boxes meet, into `{a, b, intersects, within}`:
- `intersects` is true when the polygons share at least a point;
- `within` is true when a lies inside b, boundary contacts allowed (`ST_Within(a, b)`).

When the boundaries do not cross, the answer comes from locating a vertex of each ring in the other polygon.  The
one case left undecided is a ring lying entirely on the other polygon's boundary: `within` is then null.  Despite its
name, `spatial.relate` does not return a DE-9IM matrix, as PostGIS `ST_Relate` does: use
[spatial.de9im_staged](geo_de9im.md) for the full matrix and the other predicates.

Pairs may be given in batches (pairs of a range of `fid` of `<la>`), one query each, to bound memory.

Differences from PostGIS:
- the test is exact on coordinates rounded to 1e-7 degree (`int64` orientation tests);
- polygons only, which should be valid; planar in longitude and latitude, as PostGIS `geometry` (`spatial.prepare`
  refuses a polygon in projected coordinates, see [spatial.prepare](geo_prepare.md)).

## Examples

---

Layer `regions`: two adjacent squares.  Layer `zones`: a rectangle across both (1), a small square inside West (2), and a
square far away (3).

```mdtest-input regions.json
{"fid":1,"name":"West","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"name":"East","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]]}}
```
```mdtest-input zones.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.82],[-71.15,46.82],[-71.15,46.88],[-71.25,46.88],[-71.25,46.82]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.28,46.82],[-71.26,46.82],[-71.26,46.84],[-71.28,46.84],[-71.28,46.82]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.0,46.8],[-70.9,46.8],[-70.9,46.9],[-71.0,46.9],[-71.0,46.8]]]]}}
```

Prepare both layers, then find their contacts:

```mdtest-command dir=lib
super db init -q ~/lake
for t in "fid geo_rings" "eid geo_edges" "key geo_cells" "key geo_bands" "fid geo_boxes" "a contacts" \
         "fid regions" "fid zones"; do
  super db -attach ~/lake create -q -orderby $t
done
super db -attach ~/lake load -q -use regions ~/regions.json
super db -attach ~/lake load -q -use zones ~/zones.json
for l in regions zones; do
  super db -attach ~/lake -o /dev/null -c "import spatial from $l | values {layer:'$l', fid, geometry} | spatial.prepare"
done
super db -attach ~/lake -o /dev/null -c "import spatial spatial.contacts 'zones', 'regions' | load contacts"
super db -attach ~/lake -s -c "from contacts | values {a, b, x, t} | sort a, b"
```
```mdtest-output
{a:1,b:1,x:true,t:false}
{a:1,b:2,x:true,t:false}
```

Only zone 1 has contacts: its sides cross the shared side of the two squares.  Zone 2, inside West without touching its
boundary, and zone 3, far away, have none; `spatial.relate` decides such pairs from the location of a vertex of each ring.

---

Pipe syntax: every pair whose boxes meet (from the table `geo_boxes`), then the predicates.

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  from geo_boxes | where layer == 'zones'
  | join (from geo_boxes | where layer == 'regions') as {Z, M}
    on Z.x0 <= M.x1 and Z.x1 >= M.x0 and Z.y0 <= M.y1 and Z.y1 >= M.y0
  | values {a:Z.fid, b:M.fid}
  | spatial.relate 'zones', 'regions'
  | sort a, b"
```
```mdtest-output
{a:1,b:1,intersects:true,within:false}
{a:1,b:2,intersects:true,within:false}
{a:2,b:1,intersects:true,within:true}
```

Zone 3 gets no row: its box meets no region box, so the candidate join drops it before `spatial.relate`.  A pair missing
from the input is not reported as disjoint (`intersects` false); it is simply absent.

---

SQL for the candidate pairs, then the operator, then the names: a SQL query can be followed by pipe operators.
After an operator that itself contains joins, write the last join as `fork (pass) (from regions) | join as {R, M}`:
the form `join (from regions) as {R, M}` is refused there ("join requires two upstream parallel query paths").

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  SELECT z.fid AS a, m.fid AS b
  FROM geo_boxes AS z JOIN geo_boxes AS m
    ON z.x0 <= m.x1 AND z.x1 >= m.x0 AND z.y0 <= m.y1 AND z.y1 >= m.y0
  WHERE z.layer = 'zones' AND m.layer = 'regions'
  | spatial.relate 'zones', 'regions'
  | where within
  | fork (pass) (from regions)
  | join as {R, M} on R.b = M.fid
  | values {zone:R.a, region:M.name}"
```
```mdtest-output
{zone:2,region:"West"}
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

Load and prepare the two layers in the database of the examples, then their contacts:

```mdtest-command dir=lib
for t in "fid mrc" "fid aires"; do super db -attach ~/lake create -q -orderby $t; done
for l in mrc aires; do
  super db -attach ~/lake load -q -use $l ~/$l.json
  super db -attach ~/lake -o /dev/null -c "import spatial from $l | values {layer:'$l', fid, geometry} | spatial.prepare"
done
super db -attach ~/lake -o /dev/null -c "import spatial spatial.contacts 'aires', 'mrc' | load contacts"
super db -attach ~/lake -s -c "from contacts | where la == 'aires' | values {a, b, x, t} | sort a, b"
```
```mdtest-output
{a:1,b:10,x:true,t:false}
{a:1,b:11,x:true,t:false}
{a:3,b:10,x:true,t:false}
{a:5,b:10,x:false,t:true}
```

The national park and Duchesnay cross the limits of an MRC (`x`); the Plage-Jacques-Cartier park only touches one (`t`).

---

**Which MRC does each protected area lie in, and which areas straddle a limit?**

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  from geo_boxes | where layer == 'aires'
  | join (from geo_boxes | where layer == 'mrc') as {A, M}
    on A.x0 <= M.x1 and A.x1 >= M.x0 and A.y0 <= M.y1 and A.y1 >= M.y0
  | values {a:A.fid, b:M.fid}
  | spatial.relate 'aires', 'mrc'
  | where intersects
  | values {area:a, mrc:b, whole:within} | sort area, mrc"
```
```mdtest-output
{area:1,mrc:10,whole:false}
{area:1,mrc:11,whole:false}
{area:2,mrc:11,whole:true}
{area:3,mrc:10,whole:false}
{area:5,mrc:10,whole:false}
```

Mont-Sainte-Anne (2) lies wholly in La Côte-de-Beaupré (11); the national park (1) is in both MRC, in neither as a whole; Duchesnay (3) is partly in La Jacques-Cartier.  The Plage-Jacques-Cartier park (5) touches it: `intersects` is true for a shared boundary too, and `within` false.  The Montmorency falls (4) meet no MRC.

---

**Count the protected areas wholly inside each MRC**, with the names:

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  SELECT a.fid AS a, m.fid AS b
  FROM geo_boxes AS a JOIN geo_boxes AS m
    ON a.x0 <= m.x1 AND a.x1 >= m.x0 AND a.y0 <= m.y1 AND a.y1 >= m.y0
  WHERE a.layer = 'aires' AND m.layer = 'mrc'
  | spatial.relate 'aires', 'mrc'
  | where within
  | fork (pass) (from mrc)
  | join as {R, M} on R.b = M.fid
  | aggregate areas:=count() by mrc:=M.name"
```
```mdtest-output
{mrc:"La Côte-de-Beaupré",areas:1}
```

## See also

- PostGIS [ST_Intersects](https://postgis.net/docs/ST_Intersects.html), [ST_Within](https://postgis.net/docs/ST_Within.html)
- [spatial.de9im_staged](geo_de9im.md), the full matrix; [spatial.prepare](geo_prepare.md)
