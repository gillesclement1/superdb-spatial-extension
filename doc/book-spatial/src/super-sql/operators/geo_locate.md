# geo_locate

*Operator*

the polygons of a layer that hold each point

## Synopsis

```
geo_prepare_locate
geo_locate <layer>
```
```
geo_prepare_locate  input:  {layer: string, fid: int64, geometry: MultiPolygon}
                    loads:  tables geo_bands, geo_boxes
geo_locate          input:  {pid: any, lon: float64, lat: float64}
                    output: {pid: any, fid: int64, loc: int64}
```

Library: `geo-rel.spq`.  PostGIS equivalents: `ST_Intersects(point, polygon)`,
`ST_Contains(polygon, point)`, `ST_Covers(polygon, point)`.

## Description

The `geo_locate` operator finds, for each point `{pid, lon, lat}`, the
polygons of layer `<layer>` that hold it.  It outputs one row
`{pid, fid, loc}` per polygon `fid` holding point `pid`:
- `loc` is 1 when the point is in the interior of the polygon;
- `loc` is 2 when it is on the boundary.

A point outside every polygon gives no row.  A point on a boundary shared by
two polygons gives a row for each.

In PostGIS terms, `loc` 1 or 2 is `ST_Intersects` (and `ST_Covers`), and
`loc` 1 alone is `ST_Contains`, which is false for a point on the boundary.
PostGIS finds the candidate polygons with a GiST index on their bounding
boxes, then tests each.  `geo_locate` does the same with joins:
- each point meets the boxes of the polygons near it in a multilevel grid;
- it is then tested against the edges of those polygons that cross its
  latitude, found by a join on horizontal bands.

The polygons must first be prepared, once, with `geo_prepare_locate`.  It
loads tables `geo_bands` and `geo_boxes` of the current database, which are
shared by all layers (each row carries its `layer`).  A layer may be
prepared in several queries, by ranges of `fid`, to bound memory.

Differences from PostGIS:
- the test is exact: coordinates are rounded to 1e-7 degree (about 1 cm),
  and the crossing-number test runs on integers in `int64`.  A point exactly
  on an edge is always found on the boundary, which floating point cannot
  guarantee;
- it is planar in longitude and latitude, as PostGIS `geometry` (not
  `geography`): an edge is the straight segment between its ends in degrees;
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
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "from regions | values {layer:'regions', fid, geometry} | geo_prepare_locate"
super db -attach ~/lake -s -c "from geo_boxes"
```
```mdtest-output
{layer:"regions",fid:1,x0:-713000000,y0:468000000,x1:-712000000,y1:469000000}
{layer:"regions",fid:2,x0:-712000000,y0:468000000,x1:-711000000,y1:469000000}
```

The boxes are in units of 1e-7 degree (-713000000 is -71.3°), and the two boxes share the side x = -712000000.  A box only
selects candidate polygons: a point inside a box can still be outside its polygon, which the exact test of `geo_locate`
settles.

---

Pipe syntax: point 2 is on the boundary of both squares, point 3 is in
neither.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-rel.spq -s -c "from pts | geo_locate 'regions' | sort pid, fid"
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
super db -attach ~/lake -I geo-rel.spq -s -c "
  SELECT p.pid AS pid, m.name AS name
  FROM (FROM pts | geo_locate 'regions') AS p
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

## See also

- PostGIS [ST_Intersects](https://postgis.net/docs/ST_Intersects.html),
  [ST_Contains](https://postgis.net/docs/ST_Contains.html),
  [ST_Covers](https://postgis.net/docs/ST_Covers.html)
- [geo_de9im_staged](geo_de9im.md), for polygon pairs
