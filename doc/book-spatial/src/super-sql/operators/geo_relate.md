# geo_relate

*Operator*

whether polygon pairs of two layers intersect, and whether one lies within the other

## Synopsis

```
geo_contacts <la>, <lb>
geo_relate <la>, <lb>
```
```
geo_contacts  output: {la: string, lb: string, a: int64, b: int64, x: bool, t: bool}   (to load into geo_contacts)
geo_relate    input:  {a: int64, b: int64}
              output: {a: int64, b: int64, intersects: bool, within: bool | null}
```

Library: `geo-rel.spq`.  PostGIS equivalents: `ST_Intersects(a, b)`, `ST_Within(a, b)` (that is,
`ST_Contains(b, a)`), for two polygons.

## Description

Both layers must first be prepared with [geo_prepare](geo_prepare.md) (the five tables).

`geo_contacts <la>, <lb>` finds, once for the two layers, the pairs of polygons whose boundaries meet: `x` is true
when two edges cross properly, `t` when they touch (a vertex on an edge, or edges along each other).  Its rows go
into the table `geo_contacts`.

`geo_relate <la>, <lb>` then turns pairs `{a, b}` (`fid` a of layer `<la>`, `fid` b of layer `<lb>`), usually those
whose boxes meet, into `{a, b, intersects, within}`:
- `intersects` is true when the polygons share at least a point;
- `within` is true when a lies inside b, boundary contacts allowed (`ST_Within(a, b)`).

When the boundaries do not cross, the answer comes from locating a vertex of each ring in the other polygon.  The
one case left undecided is a ring lying entirely on the other polygon's boundary: `within` is then null.  Despite its
name, `geo_relate` does not return a DE-9IM matrix, as PostGIS `ST_Relate` does: use
[geo_de9im_staged](geo_de9im.md) for the full matrix and the other predicates.

Pairs may be given in batches (pairs of a range of `fid` of `<la>`), one query each, to bound memory.

Differences from PostGIS:
- the test is exact on coordinates rounded to 1e-7 degree (`int64` orientation tests);
- polygons only, which should be valid; planar in longitude and latitude, as PostGIS `geometry`.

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
for t in "fid geo_rings" "eid geo_edges" "key geo_cells" "key geo_bands" "fid geo_boxes" "a geo_contacts" \
         "fid regions" "fid zones"; do
  super db -attach ~/lake create -q -orderby $t
done
super db -attach ~/lake load -q -use regions ~/regions.json
super db -attach ~/lake load -q -use zones ~/zones.json
for l in regions zones; do
  super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "from $l | values {layer:'$l', fid, geometry} | geo_prepare"
done
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "geo_contacts 'zones', 'regions' | load geo_contacts"
super db -attach ~/lake -s -c "from geo_contacts | values {a, b, x, t} | sort a, b"
```
```mdtest-output
{a:1,b:1,x:true,t:false}
{a:1,b:2,x:true,t:false}
```

Only zone 1 has contacts: its sides cross the shared side of the two squares.  Zone 2, inside West without touching its
boundary, and zone 3, far away, have none; `geo_relate` decides such pairs from the location of a vertex of each ring.

---

Pipe syntax: every pair whose boxes meet (from the table `geo_boxes`), then the predicates.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-rel.spq -s -c "
  from geo_boxes | where layer == 'zones'
  | join (from geo_boxes | where layer == 'regions') as {Z, M}
    on Z.x0 <= M.x1 and Z.x1 >= M.x0 and Z.y0 <= M.y1 and Z.y1 >= M.y0
  | values {a:Z.fid, b:M.fid}
  | geo_relate 'zones', 'regions'
  | sort a, b"
```
```mdtest-output
{a:1,b:1,intersects:true,within:false}
{a:1,b:2,intersects:true,within:false}
{a:2,b:1,intersects:true,within:true}
```

Zone 3 gets no row: its box meets no region box, so the candidate join drops it before `geo_relate`.  A pair missing
from the input is not reported as disjoint (`intersects` false); it is simply absent.

---

SQL for the candidate pairs, then the operator, then the names: a SQL query can be followed by pipe operators.
After an operator that itself contains joins, write the last join as `fork (pass) (from regions) | join as {R, M}`:
the form `join (from regions) as {R, M}` is refused there ("join requires two upstream parallel query paths").

```mdtest-command dir=lib
super db -attach ~/lake -I geo-rel.spq -s -c "
  SELECT z.fid AS a, m.fid AS b
  FROM geo_boxes AS z JOIN geo_boxes AS m
    ON z.x0 <= m.x1 AND z.x1 >= m.x0 AND z.y0 <= m.y1 AND z.y1 >= m.y0
  WHERE z.layer = 'zones' AND m.layer = 'regions'
  | geo_relate 'zones', 'regions'
  | where within
  | fork (pass) (from regions)
  | join as {R, M} on R.b = M.fid
  | values {zone:R.a, region:M.name}"
```
```mdtest-output
{zone:2,region:"West"}
```

## See also

- PostGIS [ST_Intersects](https://postgis.net/docs/ST_Intersects.html), [ST_Within](https://postgis.net/docs/ST_Within.html)
- [geo_de9im_staged](geo_de9im.md), the full matrix; [geo_prepare](geo_prepare.md)
