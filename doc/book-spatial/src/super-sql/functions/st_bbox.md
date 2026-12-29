# st_* bounding box

*Functions*

the bounds of a geometry, in degrees

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (include all four).  The examples run in the
`lib/` directory.  Geometries are GeoJSON values or typed ones, either form as an argument
(see [Types](../types.md) and [Queries on Typed Geometries](../typed-geometries.md)); the names are in
lower case only (`spatial.area`, not `ST_Area`): user functions of SuperSQL are case sensitive.

The bounding box is the smallest rectangle, in longitude and latitude, that holds every position (of every member, for a GeometryCollection).  An empty geometry has no bounding box: these functions give the error `"st: empty geometry"`.

| Function | Returns |
|---|---|
| [`spatial.xmin`](#spatialxmin) | float64 |
| [`spatial.ymin`](#spatialymin) | float64 |
| [`spatial.xmax`](#spatialxmax) | float64 |
| [`spatial.ymax`](#spatialymax) | float64 |
| [`spatial.envelope`](#spatialenvelope) | Polygon \| Point |
| [`spatial.expand`](#spatialexpand) | Polygon |
| [`spatial.addbbox`](#spatialaddbbox) | geometry |
| [`spatial.dropbbox`](#spatialdropbbox) | geometry |
| [`spatial.hasbbox`](#spatialhasbbox) | bool |

The common uses below read a small file of shapes, drawn roughly: a lake with an island (a hole), a municipality of
two islands, a river and a weather station.

```mdtest-input formes.json
{"name":"Lac Saint-Charles","g":{"type":"Polygon","coordinates":[[[-71.39,46.90],[-71.37,46.90],[-71.36,46.93],[-71.38,46.94],[-71.39,46.90]],[[-71.38,46.915],[-71.375,46.915],[-71.375,46.92],[-71.38,46.92],[-71.38,46.915]]]}}
{"name":"Saint-François-de-l'Île-d'Orléans","g":{"type":"MultiPolygon","coordinates":[[[[-70.85,46.97],[-70.80,46.97],[-70.80,47.01],[-70.85,47.01],[-70.85,46.97]]],[[[-70.78,47.02],[-70.77,47.02],[-70.77,47.03],[-70.78,47.03],[-70.78,47.02]]]]}}
{"name":"Rivière Saint-Charles","g":{"type":"LineString","coordinates":[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}}
{"name":"Québec/Jean-Lesage station","g":{"type":"Point","coordinates":[-71.38,46.79]}}
```

## spatial.xmin

```
spatial.xmin(g geometry) -> float64
```

PostGIS: `ST_XMin(box3d)`.

The smallest longitude.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.xmin({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
-71.3
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**The western limit of each shape**, to sort a layer from west to east:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | values {name, west:spatial.xmin(g)} | sort west"
```
```mdtest-output
{name:"Lac Saint-Charles",west:-71.39}
{name:"Québec/Jean-Lesage station",west:-71.38}
{name:"Rivière Saint-Charles",west:-71.37}
{name:"Saint-François-de-l'Île-d'Orléans",west:-70.85}
```

## spatial.ymin

```
spatial.ymin(g geometry) -> float64
```

PostGIS: `ST_YMin(box3d)`.

The smallest latitude.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.ymin({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
46.8
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**Shapes that reach south of 46.85°**, a quick filter on the box before an exact test:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | values {name, south:spatial.ymin(g) < 46.85}"
```
```mdtest-output
{name:"Lac Saint-Charles",south:false}
{name:"Saint-François-de-l'Île-d'Orléans",south:false}
{name:"Rivière Saint-Charles",south:true}
{name:"Québec/Jean-Lesage station",south:true}
```

## spatial.xmax

```
spatial.xmax(g geometry) -> float64
```

PostGIS: `ST_XMax(box3d)`.

The largest longitude.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.xmax({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
-71.2
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**The width in degrees of longitude** of each area:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where spatial.dimension(g) == 2 | values {name, deg:round((spatial.xmax(g) - spatial.xmin(g)) * 1000) / 1000}"
```
```mdtest-output
{name:"Lac Saint-Charles",deg:0.03}
{name:"Saint-François-de-l'Île-d'Orléans",deg:0.08}
```

## spatial.ymax

```
spatial.ymax(g geometry) -> float64
```

PostGIS: `ST_YMax(box3d)`.

The largest latitude.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.ymax({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
46.85
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**The extent of the whole layer**, south to north, to frame a map:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | aggregate s:=min(spatial.ymin(g)), n:=max(spatial.ymax(g))"
```
```mdtest-output
{s:46.79,n:47.03}
```

## spatial.envelope

```
spatial.envelope(g geometry) -> Polygon | Point
```

PostGIS: `ST_Envelope(geom)`.

The bounding box as a polygon (a point is its own envelope).

Difference from PostGIS: the ring starts at (xmin ymin) and goes through (xmin ymax), as `ST_MakeEnvelope`; PostGIS gives the same ring, but a degenerate box (a vertical or horizontal line) is not reduced to a line here.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.envelope({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.3,46.85],[-71.2,46.85],[-71.2,46.8],[-71.3,46.8]]]}
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**The box of the lake**, as a polygon to draw or to cut a raster with:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where name == 'Lac Saint-Charles' | values spatial.astext(spatial.envelope(g))"
```
```mdtest-output
"POLYGON((-71.39 46.9,-71.39 46.94,-71.36 46.94,-71.36 46.9,-71.39 46.9))"
```

## spatial.expand

```
spatial.expand(g geometry, d number) -> Polygon
```

PostGIS: `ST_Expand(geom, d)`.

The bounding box grown by `d` degrees on every side.

Difference from PostGIS: `d` is in degrees (PostGIS `geometry`), not metres.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.expand(spatial.point(-71.2, 46.8), 0.01)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Polygon"={coordinates:[["spatial.Position"]],bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[[[-71.21000000000001,46.79],[-71.21000000000001,46.809999999999995],[-71.19,46.809999999999995],[-71.19,46.79],[-71.21000000000001,46.79]]]}::spatial.Polygon
```

### Common uses

*Speed at scale: [Transformations](../../benchmarks.md#transformations) in Benchmarks.*

**A search box 0.01° around the station** (about 1.1 km north–south, 0.75 km east–west), for a first selection of nearby shapes:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/formes.json' | where g.type == 'Point' | values spatial.astext(spatial.expand(g, 0.01))"
```
```mdtest-output
"POLYGON((-71.39 46.78,-71.39 46.8,-71.36999999999999 46.8,-71.36999999999999 46.78,-71.39 46.78))"
```

The box is in degrees: for a distance in metres, use [spatial.dwithin](st_measures.md#spatialdwithin) after it.

## spatial.addbbox

```
spatial.addbbox(g geometry) -> geometry
```

PostGIS: `ST_AddBBox(geometry)`.

`g` with its member `bbox` (RFC 7946, section 5: `[west, south, east, north]`, with the least and greatest z
when a position has one), computed from its positions; a bbox it had is replaced.  An empty geometry and a Point
come back without one: a point is its own box.

Add the bbox once, when a layer is loaded (see [The Stored Bounding Box](#the-stored-bounding-box)).

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.addbbox({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]],bbox:[-71.3,46.8,-71.2,46.9]}
```

## spatial.dropbbox

```
spatial.dropbbox(g geometry) -> geometry
```

PostGIS: `ST_DropBBox(geometry)`.

`g` without its bbox.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.dropbbox({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]],bbox:[-71.3,46.8,-71.2,46.9]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]]}
```

## spatial.hasbbox

```
spatial.hasbbox(g geometry) -> bool
```

PostGIS: `ST_HasBBox(geometry)`.

Whether `g` carries a bbox.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.hasbbox(spatial.addbbox(spatial.point(-71.2, 46.8))), spatial.hasbbox(spatial.addbbox(spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
false
true
```

## Filter by Box, Then Refine

The first step of a filter on boxes: the municipalities of Estrie whose box meets the box of a disc of 15 km around
Sherbrooke, on the extract of `data/` (why filter by box first, and the map of this example: [Boxes, Indexes and
Spatial Joins](../../geospatial/boxes.md)):

```mdtest-command dir=lib
super -s -c "import spatial
  values {ring:[unnest spatial._st_range(73) | values spatial.project(spatial.point(-71.89, 45.40), 15000.0, (this % 72) * 5.0 * pi() / 180.0).coordinates]}
  | values {w:{type:'Polygon', coordinates:[ring]}, side:'w'}
  | join (from '../../../../data/sda/estrie.jsonl') as {q, m} on true
  | values {box_meets:spatial.xmin(m.geometry) <= spatial.xmax(q.w) and spatial.xmax(m.geometry) >= spatial.xmin(q.w)
                      and spatial.ymin(m.geometry) <= spatial.ymax(q.w) and spatial.ymax(m.geometry) >= spatial.ymin(q.w)}
  | aggregate municipalities:=count() by box_meets | sort box_meets"
```
```mdtest-output
{box_meets:false,municipalities:101}
{box_meets:true,municipalities:18}
```

The exact test of two polygons is not a scalar here (`spatial.intersects` takes a point and a polygon): the map runs
it on the candidates with the DE-9IM matrix of each pair ([spatial.de9im_staged](../operators/geo_de9im.md), read by
`spatial.im_intersects`).  For "within a distance" questions, `spatial.expand` grows the box first (by degrees: a
degree of latitude is about 111 km, a degree of longitude 78 km at 45.4° N), then
[spatial.dwithin](st_measures.md#spatialdwithin) refines.  The prepared datasets of
the operators do the same at the scale of a layer: boxes and cells first, exact tests after (see
[Spatial Indexing the ADM Way](../../spatial-indexing.md) and [Joining on a Spatial Predicate](../../joins.md)).
The map is drawn by [`scripts/maps/bbox-estrie.sh`](../../scripts/maps/bbox-estrie.sh) (`sh
doc/book-spatial/src/scripts/maps/bbox-estrie.sh data map.svg` at the root of the repository).

## The Stored Bounding Box

A geometry may carry its bounding box in the member `bbox` that GeoJSON defines (RFC 7946, section 5), the field
`bbox?:BBox` of the named types (`type BBox = [float64]`, in `geo-types.spq`).  `spatial.addbbox` computes it; nothing
else in the library writes it.  Once a layer is loaded with its boxes, these functions read them:

| Functions | Pairs | What the box saves |
|---|---|---|
| `spatial.contains`, `spatial.within`, `spatial.covers`, `spatial.coveredby`, `spatial.intersects`, `spatial.disjoint` | a point and a polygon | a point outside the box is outside the polygon: no ring is read |
| `spatial.dwithin` | a point and a line or a polygon | a point farther than the distance from the box is farther from the geometry: no distance is computed |
| `spatial.xmin`, `spatial.ymin`, `spatial.xmax`, `spatial.ymax`, `spatial.envelope`, `spatial.expand` | one geometry | the bounds are read from the box, not from the positions |

For `spatial.dwithin`, the box is grown by the distance, with margins on the safe side: 1 degree of latitude counted as
110 000 m (it is never less than 110 574 m), and the margin in longitude computed on a sphere 1 % smaller than the
mean radius, at the latitude of the box farthest from the equator; above 89° of latitude, longitude is not tested.
These margins are in degrees: on projected coordinates (a coordinate beyond 360, see
[st_* measures](st_measures.md)), `spatial.dwithin` does not read the box and computes every distance.
A box whose west is greater than its east crosses the antimeridian (RFC 7946, section 5.2) and is read so.

The answers do not change, errors included: `validation/bbox/validate.sh` compares 16 200 pairs on the predicates,
with and without the box, in both forms (GeoJSON and typed), boundaries, holes, lines, empty geometries,
collections, a polygon at 180° and a point near a pole included.  Only the time changes: from 2.15 s to 0.03 s for
50 000 points outside the box of Montréal (see [Benchmarks](../../benchmarks.md#bbox)).

A layer of municipalities (simplified outlines, for the example), loaded with its boxes, then the schools in each:

```mdtest-input municipalities.json
{"code":"A","name":"Lakeside","g":{"type":"Polygon","coordinates":[[[-71.30,46.80],[-71.20,46.80],[-71.20,46.90],[-71.30,46.90],[-71.30,46.80]]]}}
{"code":"B","name":"Riverbend","g":{"type":"Polygon","coordinates":[[[-71.20,46.80],[-71.05,46.80],[-71.10,46.95],[-71.20,46.90],[-71.20,46.80]]]}}
```
```mdtest-input schools.json
{"sid":1,"p":{"type":"Point","coordinates":[-71.25,46.85]}}
{"sid":2,"p":{"type":"Point","coordinates":[-71.12,46.86]}}
{"sid":3,"p":{"type":"Point","coordinates":[-70.50,46.50]}}
```

```mdtest-command dir=lib
super -o $HOME/municipalities.bsup -c "import spatial
  from '$HOME/municipalities.json' | values {code, name, g:spatial.addbbox(g)}" &&
super -s -c "import spatial
  from '$HOME/schools.json' | values {...this, k:0}
  | join (from '$HOME/municipalities.bsup' | values {...this, k:0}) as {S, M} on S.k = M.k
  | where spatial.contains(M.g, S.p)
  | values {sid:S.sid, code:M.code}
  | sort sid"
```
```mdtest-output
{sid:1,code:"A"}
{sid:2,code:"B"}
```

The join pairs every school with every municipality (a nested loop: see [Joining on a Spatial Predicate](../../joins.md)).
School 3 is outside both boxes, so both of its pairs are rejected by four comparisons, without the point-in-polygon
test; schools 1 and 2 are tested only against the municipalities whose box holds them.

### The Box Is Trusted

The functions read the box as PostGIS reads the box it caches: they do not check it.  A box that does not hold the
geometry gives wrong answers.  Here the box says the polygon is near Montréal, and the point in the middle of the
square is reported outside:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]],bbox:[-74,45.4,-73.5,45.7]}, spatial.point(-71.25, 46.85)), spatial.xmin({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]],bbox:[-74,45.4,-73.5,45.7]})"
```
```mdtest-output
false
-74.
```

A box goes wrong when it is written by hand, when it comes from a file whose `bbox` does not match its coordinates,
or when a query changes the coordinates of a geometry and keeps the rest (`{...g, coordinates:…}`).  After such a
change, compute the box again with `spatial.addbbox`, or remove it with `spatial.dropbbox`.  The functions of the library that
build a geometry (`spatial.translate`, `spatial.affine`, `spatial.snaptogrid`, `spatial.multi`, …) return it without a box: their
results are right, but the predicates read every ring again until `spatial.addbbox` is run on them.

```mdtest-command dir=lib
super -s -c "import spatial values {g:spatial.translate(spatial.addbbox(spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)), 0.5, 0.0)} | values [spatial.hasbbox(g), spatial.hasbbox(spatial.addbbox(g))], spatial.xmin(spatial.addbbox(g))"
```
```mdtest-output
[false,true]
-70.8
```

## In SQL

The same functions in a SQL query, on this file:

```mdtest-input places.json
{"id":1,"name":"square","g":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"id":2,"name":"road","g":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}}
{"id":3,"name":"stop","g":{"type":"Point","coordinates":[-71.25,46.85]}}
```

```mdtest-command dir=lib
super -static -s -c "import spatial
  SELECT id, spatial.xmin(g) AS xmin, spatial.xmax(g) AS xmax FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,xmin:-71.3,xmax:-71.2}
{id:2,xmin:-71.3,xmax:-71.2}
{id:3,xmin:-71.25,xmax:-71.25}
```

The point's box has no width (`xmin` = `xmax`), and the road has the same longitudes as the square: equal boxes do not
mean equal shapes.  An empty geometry gives the error `st: empty geometry` in its row, not a null; filter it out first
with [spatial.isempty](st_accessors.md#spatialisempty).

## See also

- [spatial.bbox](../functions/geo_geometry.md#geo_bbox), the same box for polygons as one record
- PostGIS [Bounding Box Functions](https://postgis.net/docs/reference.html#Bounding_Box_Functions)
