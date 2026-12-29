# spatial.prepare

*Operator*

prepare a polygon layer into tables: the spatial index of the extension

## Synopsis

```
spatial.prepare
spatial.prepare_locate
spatial.prepare_area
spatial.prepare_lines
spatial.prepare_valid
```
```
input:  {layer: string, fid: int64, geometry: MultiPolygon}   (MultiLineString for spatial.prepare_lines)
output: none (rows loaded into tables of the current database)
```

Library: `geo-rel.spq` (`spatial.prepare`, `spatial.prepare_locate`), `geo-area.spq` (`spatial.prepare_area`,
`spatial.prepare_lines`, which also need `geo-types.spq`, `geo.spq` and `geo-rel.spq`), `geo-valid.spq` (`spatial.prepare_valid`, see
[spatial.validate](geo_validate.md)).  PostGIS equivalent: `CREATE INDEX … USING GIST (geom)`.

## Description

Use these operators once per layer, before any operator that relates layers ([spatial.locate](geo_locate.md),
[spatial.relate](geo_relate.md), [spatial.de9im_staged](geo_de9im.md), [spatial.intersection_area](geo_intersection_area.md),
[spatial.validate](geo_validate.md)): each of those reads the tables, not the geometries.

The operators between layers do not read the geometries: they read tables, prepared once per layer, that hold
each polygon already broken down into what the tests need.  This plays the part of a spatial index in PostGIS
(see [Prepared datasets as a spatial index](../../postgis.md#prepared-datasets-as-a-spatial-index)).

Each preparation operator reads rows `{layer, fid, geometry}` and loads its tables.  The tables are shared by
all layers (every row carries its `layer`), and must be created beforehand with `super db create`.
Coordinates are rounded to 1e-7 degree and stored as `int64`, so they must be longitude and latitude: a polygon
or a line with a position whose longitude is not within [-180, 180] or whose latitude is not within [-90, 90]
(projected coordinates, in metres) is an error in the output of the operator, `{message, on: {layer, fid}}`, and
is left out of the tables.  Convert a projected layer first with [spatial.transform](../functions/st_transform.md).

The input must be:
- a MultiPolygon in `geometry` (a MultiLineString for `spatial.prepare_lines`): a Polygon fails with the error
  "indexed entity is not indexable"; [spatial.to_multipolygon](../functions/geo_geometry.md) and
  [spatial.polygons](geo_utilities.md) convert a layer;
- an integer `fid`, unique in the layer;
- at most 2^24 (16.7 million) vertices per query: the edge numbers are `fid` × 2^24 plus the vertex's rank in the
  query's input.  A larger layer is prepared in batches of `fid` (below).

| Operator | Tables it loads | Used by |
|---|---|---|
| `spatial.prepare` | `geo_rings`, `geo_edges`, `geo_cells`, `geo_bands`, `geo_boxes` | [spatial.relate](geo_relate.md), [spatial.locate](geo_locate.md) |
| `spatial.prepare_locate` | `geo_bands`, `geo_boxes` (lighter) | [spatial.locate](geo_locate.md) |
| `spatial.prepare_area` | `geo_aedges`, `geo_acells`, `geo_bands`, `geo_boxes` | [spatial.intersection_area](geo_intersection_area.md), [spatial.de9im_staged](geo_de9im.md) |
| `spatial.prepare_lines` | `geo_aedges` (with the geodesic length `s12` of each edge), `geo_acells` | [spatial.length_in](geo_intersection_area.md#geo_length_in) |
| `spatial.prepare_valid` | `geo_vrings`, `geo_vedges`, `geo_vcells`, `geo_vbands`, `geo_vpairs` | [spatial.validate](geo_validate.md) |

![One polygon with a hole, drawn three times: its edges and the first vertex of each ring; its bounding box over the grid that a point joins on; its horizontal bands, with the band of a point and the three crossings to the east that make it inside](../../images/geo-prepare-tables.svg)

The tables:
- `geo_rings {layer, fid, rid, x, y}`: the first vertex of each ring;
- `geo_edges {layer, fid, eid, rid, x1, y1, x2, y2}`: every edge;
- `geo_cells {key, layer, fid, eid, rid, x1, y1, x2, y2}`: each edge in the square cells (2^14 units of 1e-7
  degree) it crosses, for joins between edges;
- `geo_bands {key, layer, x1, y1, x2, y2}`: each edge in multilevel horizontal bands, for the crossing-number
  test of a point;
- `geo_boxes {layer, fid, x0, y0, x1, y1}`: the bounding box of each polygon;
- `geo_aedges`, `geo_acells`: the edges oriented with the interior on the left, numbered along the ring.

A layer may be prepared in several queries, each on a range of `fid`, to bound memory.  Nothing is maintained automatically: after the polygons of a layer change, delete its rows
from the tables (or recreate them) and prepare it again.

Differences from PostGIS:
- the index is a set of ordinary tables, built by a query and read by joins on equal keys (cells, bands), not a
  tree the planner chooses by itself;
- it is not updated when the data change;
- the geometry is decomposed once (edges, cells, bands), so the later tests read no geometry.

## Examples

---

Two adjacent squares, prepared as layer `regions`:

```mdtest-input regions.json
{"fid":1,"name":"West","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"name":"East","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]]}}
```

```mdtest-command dir=lib
super db init -q ~/lake
for t in "fid geo_rings" "eid geo_edges" "key geo_cells" "key geo_bands" "fid geo_boxes" "fid regions"; do
  super db -attach ~/lake create -q -orderby $t
done
super db -attach ~/lake load -q -use regions ~/regions.json
super db -attach ~/lake -o /dev/null -c "import spatial from regions | values {layer:'regions', fid, geometry} | spatial.prepare"
for t in geo_rings geo_edges geo_cells geo_bands geo_boxes; do
  echo "$t $(super db -attach ~/lake -f line -c "from $t | aggregate count()")"
done
super db -attach ~/lake -s -c "from geo_edges | where fid == 1 | values {eid, x1, y1, x2, y2} | sort eid"
```
```mdtest-output
geo_rings 2
geo_edges 8
geo_cells 496
geo_bands 12
geo_boxes 2
{eid:16777217,x1:-713000000,y1:468000000,x2:-712000000,y2:468000000}
{eid:16777218,x1:-712000000,y1:468000000,x2:-712000000,y2:469000000}
{eid:16777219,x1:-712000000,y1:469000000,x2:-713000000,y2:469000000}
{eid:16777220,x1:-713000000,y1:469000000,x2:-713000000,y2:468000000}
```

Each square gives one ring and four edges; the coordinates are the degrees times 10^7.  Each 0.1° edge crosses
about 61 cells of 2^14 units (0.0016384°), hence 62 rows per edge in `geo_cells`: the size of that table grows with
the length of the edges, not only their number.  The rank counts the vertices of the whole query, so the edges of
fid 2 are 2 × 2^24 + 6 to + 9: the numbers are unique, not consecutive per polygon.

---

The same layer prepared in two batches of `fid`, one query each (here `spatial.prepare_locate`, all that
[spatial.locate](geo_locate.md) needs):

```mdtest-command dir=lib
super db init -q ~/lake2
for t in "key geo_bands" "fid geo_boxes" "fid regions"; do super db -attach ~/lake2 create -q -orderby $t; done
super db -attach ~/lake2 load -q -use regions ~/regions.json
for r in "0 2" "2 3"; do
  set -- $r
  super db -attach ~/lake2 -o /dev/null -c "import spatial from regions | where fid >= $1 and fid < $2 | values {layer:'regions', fid, geometry} | spatial.prepare_locate"
done
super db -attach ~/lake2 -s -c "from geo_boxes | sort fid"
```
```mdtest-output
{layer:"regions",fid:1,x0:-713000000,y0:468000000,x1:-712000000,y1:469000000}
{layer:"regions",fid:2,x0:-712000000,y0:468000000,x1:-711000000,y1:469000000}
```

The boxes are those a single query gives, since each polygon is prepared whole in one batch.  A `fid` prepared
twice has its rows twice in the tables: spatial.locate and the point-in-polygon steps of the area operators keep each
box and band once, but not every operator is built for it, so the batches must not overlap.

## See also

- PostGIS [CREATE INDEX … USING GIST](https://postgis.net/workshops/postgis-intro/indexing.html)
- [spatial.locate](geo_locate.md), [spatial.relate](geo_relate.md), [spatial.intersection_area](geo_intersection_area.md),
  [spatial.de9im_staged](geo_de9im.md), [spatial.validate](geo_validate.md)
