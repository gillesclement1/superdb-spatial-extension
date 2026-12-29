# spatial.locate

*Operator*

the polygons of a layer that hold each point

## Synopsis

```
spatial.prepare_locate
spatial.locate <layer>
```
```
spatial.prepare_locate  input:  {layer: string, fid: int64, geometry: MultiPolygon}
                    loads:  tables geo_bands, geo_boxes
spatial.locate          input:  {pid: any, lon: float64, lat: float64}
                    output: {pid: any, fid: int64, loc: int64}
```

Library: `geo-rel.spq`.  PostGIS equivalents: `ST_Intersects(point, polygon)`,
`ST_Contains(polygon, point)`, `ST_Covers(polygon, point)`.

## At a Glance

| | |
|---|---|
| Units | none: `loc` is 1 inside, 2 on the boundary |
| Coordinate assumption | longitude and latitude, rounded to 1e-7 degree (about 1 cm); edges straight in longitude and latitude.  Transform a projected layer with [spatial.transform](../functions/st_transform.md) first |
| Edge cases | a point in no polygon: no row; a point on a boundary shared by two polygons: a row for each |
| Limitations | runs under `super db`, on a layer prepared once; the polygons should be valid |
| Related | [spatial.contains, spatial.covers](../functions/st_predicates.md) for one point, [Joining on a Spatial Predicate](../../joins.md), [Boxes, Indexes and Spatial Joins](../../geospatial/boxes.md) |

## Description

The `spatial.locate` operator finds, for each point `{pid, lon, lat}`, the
polygons of layer `<layer>` that hold it.  It outputs one row
`{pid, fid, loc}` per polygon `fid` holding point `pid`:
- `loc` is 1 when the point is in the interior of the polygon;
- `loc` is 2 when it is on the boundary.

A point outside every polygon gives no row.  A point on a boundary shared by
two polygons gives a row for each.

In PostGIS terms, `loc` 1 or 2 is `ST_Intersects` (and `ST_Covers`), and
`loc` 1 alone is `ST_Contains`, which is false for a point on the boundary.
PostGIS finds the candidate polygons with a GiST index on their bounding
boxes, then tests each.  `spatial.locate` does the same with joins:
- each point meets the boxes of the polygons near it in a multilevel grid;
- it is then tested against the edges of those polygons that cross its
  latitude, found by a join on horizontal bands.

The polygons must first be prepared, once, with `spatial.prepare_locate`.  It
loads tables `geo_bands` and `geo_boxes` of the current database, which are
shared by all layers (each row carries its `layer`).  A layer may be
prepared in several queries, by ranges of `fid`, to bound memory.

Differences from PostGIS:
- the test is exact: coordinates are rounded to 1e-7 degree (about 1 cm),
  and the crossing-number test runs on integers in `int64`.  A point exactly
  on an edge is always found on the boundary, which floating point cannot
  guarantee;
- it is planar in longitude and latitude, as PostGIS `geometry` (not
  `geography`): an edge is the straight segment between its ends in degrees.
  `spatial.prepare_locate` refuses a polygon in projected coordinates with an
  error that names it (see [spatial.prepare](geo_prepare.md)); a point in
  projected coordinates lies outside every polygon and gets no row;
- the polygons should be valid (rings closed, not self-intersecting).

## Examples

---

Two adjacent squares sharing the meridian -71.2, and four points: inside the
west square, on the shared side, outside both, inside the east square.

```mdtest-input regions.json
{"fid":1,"name":"West","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"name":"East","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]]}}
```
```mdtest-input pts.json
{"pid":1,"lon":-71.25,"lat":46.85}
{"pid":2,"lon":-71.2,"lat":46.85}
{"pid":3,"lon":-71.15,"lat":46.95}
{"pid":4,"lon":-71.12,"lat":46.81}
```

Create a database, load the layers, and prepare the polygons as layer `regions`:

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_bands" "fid geo_boxes" "fid regions" "pid pts"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use regions ~/regions.json
super db -attach ~/lake load -q -use pts ~/pts.json
super db -attach ~/lake -o /dev/null -c "import spatial from regions | values {layer:'regions', fid, geometry} | spatial.prepare_locate"
super db -attach ~/lake -s -c "from geo_boxes"
```
```mdtest-output
{layer:"regions",fid:1,x0:-713000000,y0:468000000,x1:-712000000,y1:469000000}
{layer:"regions",fid:2,x0:-712000000,y0:468000000,x1:-711000000,y1:469000000}
```

The boxes are in units of 1e-7 degree (-713000000 is -71.3°), and the two boxes share the side x = -712000000.  A box only
selects candidate polygons: a point inside a box can still be outside its polygon, which the exact test of `spatial.locate`
settles.

---

Pipe syntax: point 2 is on the boundary of both squares, point 3 is in
neither.

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial from pts | spatial.locate 'regions' | sort pid, fid"
```
```mdtest-output
{pid:1,fid:1,loc:1}
{pid:2,fid:1,loc:2}
{pid:2,fid:2,loc:2}
{pid:4,fid:2,loc:1}
```

Coordinates are rounded to the nearest 1e-7 degree first, so a point within 5e-8 degree of a side (a few millimetres)
is on it: at longitude -71.20000004 a point gets `loc` 2 in both squares, at -71.20000006 `loc` 1 in West.

---

SQL: the name of the region of each point, interior only (as
`ST_Contains`):

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  SELECT p.pid AS pid, m.name AS name
  FROM (FROM pts | spatial.locate 'regions') AS p
  JOIN regions AS m ON p.fid = m.fid
  WHERE p.loc = 1
  ORDER BY pid"
```
```mdtest-output
{pid:1,name:"West"}
{pid:4,name:"East"}
```

Point 2 drops out because it lies on the boundary of both squares, as `ST_Contains` would drop it; with `p.loc <= 2`
(`ST_Intersects`) it would come out twice, once in each square.

## Common uses

*Speed at scale: [Joins and relations](../../benchmarks.md#joins-and-relations) in Benchmarks.*

---

**Which MRC is each school in?**  Two regional county municipalities (MRC) north of Québec City, drawn as rough
rectangles, and four schools given by their coordinates:

```mdtest-input mrc.json
{"fid":10,"name":"La Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.6,46.85],[-71.25,46.85],[-71.25,47.3],[-71.6,47.3],[-71.6,46.85]]]]}}
{"fid":11,"name":"La Côte-de-Beaupré","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.9],[-70.6,46.9],[-70.6,47.4],[-71.25,47.4],[-71.25,46.9]]]]}}
```
```mdtest-input ecoles.json
{"pid":1,"level":"primary","lon":-71.4,"lat":46.95}
{"pid":2,"level":"secondary","lon":-71.47,"lat":46.93}
{"pid":3,"level":"primary","lon":-70.95,"lat":47.03}
{"pid":4,"level":"primary","lon":-71.22,"lat":46.81}
```
```mdtest-command dir=lib
for t in "fid mrc" "pid ecoles"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use mrc ~/mrc.json
super db -attach ~/lake load -q -use ecoles ~/ecoles.json
super db -attach ~/lake -o /dev/null -c "import spatial from mrc | values {layer:'mrc', fid, geometry} | spatial.prepare_locate"
super db -attach ~/lake -s -c "import spatial
  SELECT e.pid AS school, m.name AS mrc
  FROM (FROM ecoles | spatial.locate 'mrc') AS e
  JOIN mrc AS m ON e.fid = m.fid
  ORDER BY school"
```
```mdtest-output
{school:1,mrc:"La Jacques-Cartier"}
{school:2,mrc:"La Jacques-Cartier"}
{school:3,mrc:"La Côte-de-Beaupré"}
```

School 4 is in Québec City, outside both MRC: it has no row.  A `LEFT JOIN` from `ecoles` keeps it with a null MRC.

---

**How many contaminated sites does each MRC hold?**  Count the rows of `spatial.locate` by polygon:

```mdtest-input terrains.json
{"pid":101,"lon":-71.45,"lat":46.9}
{"pid":102,"lon":-71.3,"lat":47.1}
{"pid":103,"lon":-71.0,"lat":47.0}
{"pid":104,"lon":-70.9,"lat":47.05}
{"pid":105,"lon":-70.8,"lat":47.2}
```
```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby pid terrains
super db -attach ~/lake load -q -use terrains ~/terrains.json
super db -attach ~/lake -s -c "import spatial
  from terrains | spatial.locate 'mrc'
  | aggregate sites:=count() by fid | sort fid"
```
```mdtest-output
{fid:10,sites:2}
{fid:11,sites:3}
```

A layer is prepared once: the same tables `geo_bands` and `geo_boxes` answer for the schools and for the sites.

## See also

- PostGIS [ST_Intersects](https://postgis.net/docs/ST_Intersects.html),
  [ST_Contains](https://postgis.net/docs/ST_Contains.html),
  [ST_Covers](https://postgis.net/docs/ST_Covers.html)
- [spatial.de9im_staged](geo_de9im.md), for polygon pairs
