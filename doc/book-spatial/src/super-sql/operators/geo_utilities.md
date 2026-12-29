# geo_* utilities

*Operators*

polygon files prepared for joins, and a grid join of points and boxes

## Synopsis

```
spatial.polygons
spatial.box_cells <xmin>, <ymin>, <xmax>, <ymax>
spatial.point_cells <lon>, <lat>
```
```
spatial.polygons     input:  {...fields, geometry: Polygon | MultiPolygon}
                 output: {...fields, geometry: MultiPolygon, fid: int64, xmin, ymin, xmax, ymax}
spatial.box_cells    output: each input row with geo_cell: int64, one to four rows per box
spatial.point_cells  output: each input row with geo_cell: int64, sixteen rows per point
```

Library: `geo.spq` (with `geo-types.spq`).  PostGIS equivalents: `ST_Multi(geom)`, `Box2D(geom)` / `ST_XMin` …, and the GiST index for
the grid join.

## Description

<a id="geo_polygons"></a>`spatial.polygons` prepares a polygon file for joins: geometry as `MultiPolygon`, a unique
`fid` (the row number), and the box: the functions
[spatial.to_multipolygon and spatial.bbox](../functions/geo_geometry.md) applied to every row.

<a id="geo_box_cells"></a>`spatial.box_cells` and `spatial.point_cells` make a point-in-box join a hash join:
- each box gets the grid level where it fits in one cell (cells of 32° at level 0, halved at each level down to
  level 15, about 0.001°), so it covers one to four cells;
- each point gets its cell at each of the 16 levels;
- a point and a box that share a `geo_cell` are candidates; the box test, then the exact test, decide.

A point meets a box once: it has one cell per level, and the box is at one level.  The grid has its origin at
(-80, 44); points and boxes elsewhere work too (negative cell indexes).  [spatial.locate](geo_locate.md) uses its
own multilevel grid on the prepared datasets; these two operators serve when the polygons are in a file.

Differences from PostGIS: the boxes are records in degrees, not a `box2d` type; the grid join is written in the
query, where PostGIS uses its index implicitly.

## Examples

---

Normalised polygons with their boxes:

```mdtest-input polys.json
{"code":"W","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"code":"E","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.8]]]]}}
```

```mdtest-command dir=lib
super -s -c "import spatial spatial.polygons | values {fid, code, type:geometry.type, xmin, ymin, xmax, ymax} | sort fid" ~/polys.json
```
```mdtest-output
{fid:1,code:"W",type:"MultiPolygon",xmin:-71.3,ymin:46.8,xmax:-71.2,ymax:46.9}
{fid:2,code:"E",type:"MultiPolygon",xmin:-71.2,ymin:46.8,xmax:-71.1,ymax:46.9}
```

The box of E, a triangle, is the box of its three vertices.  `fid` is the row number in the order the rows arrive:
another order of the file gives other numbers, so keep the `fid` with the output rather than recomputing it.

---

Points in boxes by the grid join, then the exact test ([spatial.covers](../functions/st_predicates.md#spatialcovers)):

```mdtest-input pts.json
{"pid":1,"lon":-71.25,"lat":46.85}
{"pid":2,"lon":-71.12,"lat":46.85}
{"pid":3,"lon":-71.15,"lat":46.88}
```

```mdtest-command dir=lib
super -o ~/p.bsup -c "import spatial spatial.polygons" ~/polys.json
super -s -c "import spatial
  from '$HOME/pts.json' | spatial.point_cells lon, lat
  | join (from '$HOME/p.bsup' | spatial.box_cells xmin, ymin, xmax, ymax) as {P, C} on P.geo_cell = C.geo_cell
  | where P.lon >= C.xmin and P.lon <= C.xmax and P.lat >= C.ymin and P.lat <= C.ymax
  | where spatial.covers(C.geometry, spatial.point(P.lon, P.lat))
  | values {pid:P.pid, code:C.code}
  | sort pid"
```
```mdtest-output
{pid:1,code:"W"}
{pid:2,code:"E"}
```

Point 3 is in the box of the east triangle but not in the triangle.

## See also

- [spatial.to_multipolygon, spatial.bbox](../functions/geo_geometry.md), [spatial.locate](geo_locate.md), [spatial.xmin, spatial.envelope](../functions/st_bbox.md), [spatial.multi](../functions/st_constructors.md#spatialmulti)
