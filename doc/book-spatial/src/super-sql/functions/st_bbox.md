# st_* bounding box

*Functions*

the bounds of a geometry, in degrees

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (include all four).  The examples run in the
`lib/` directory.  Geometries are GeoJSON values or typed ones, either form as an argument
(see [Types](../types.md) and [Queries on Typed Geometries](../typed-geometries.md)); the names are in
lower case only (`st_area`, not `ST_Area`): user functions of SuperSQL are case sensitive.

The bounding box is the smallest rectangle, in longitude and latitude, that holds every position (of every member, for a GeometryCollection).  An empty geometry has no bounding box: these functions give the error `"st: empty geometry"`.

| Function | Returns |
|---|---|
| [`st_xmin`](#st_xmin) | float64 |
| [`st_ymin`](#st_ymin) | float64 |
| [`st_xmax`](#st_xmax) | float64 |
| [`st_ymax`](#st_ymax) | float64 |
| [`st_envelope`](#st_envelope) | Polygon \| Point |
| [`st_expand`](#st_expand) | Polygon |
| [`st_addbbox`](#st_addbbox) | geometry |
| [`st_dropbbox`](#st_dropbbox) | geometry |
| [`st_hasbbox`](#st_hasbbox) | bool |

The common uses below read a small file of shapes, drawn roughly: a lake with an island (a hole), a municipality of
two islands, a river and a weather station.

```mdtest-input formes.json
{"name":"Lac Saint-Charles","g":{"type":"Polygon","coordinates":[[[-71.39,46.90],[-71.37,46.90],[-71.36,46.93],[-71.38,46.94],[-71.39,46.90]],[[-71.38,46.915],[-71.375,46.915],[-71.375,46.92],[-71.38,46.92],[-71.38,46.915]]]}}
{"name":"Saint-François-de-l'Île-d'Orléans","g":{"type":"MultiPolygon","coordinates":[[[[-70.85,46.97],[-70.80,46.97],[-70.80,47.01],[-70.85,47.01],[-70.85,46.97]]],[[[-70.78,47.02],[-70.77,47.02],[-70.77,47.03],[-70.78,47.03],[-70.78,47.02]]]]}}
{"name":"Rivière Saint-Charles","g":{"type":"LineString","coordinates":[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}}
{"name":"Québec/Jean-Lesage station","g":{"type":"Point","coordinates":[-71.38,46.79]}}
```

## st_xmin

```
st_xmin(g geometry) -> float64
```

PostGIS: `ST_XMin(box3d)`.

The smallest longitude.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_xmin({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
-71.3
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**The western limit of each shape**, to sort a layer from west to east:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | values {name, west:st_xmin(g)} | sort west"
```
```mdtest-output
{name:"Lac Saint-Charles",west:-71.39}
{name:"Québec/Jean-Lesage station",west:-71.38}
{name:"Rivière Saint-Charles",west:-71.37}
{name:"Saint-François-de-l'Île-d'Orléans",west:-70.85}
```

## st_ymin

```
st_ymin(g geometry) -> float64
```

PostGIS: `ST_YMin(box3d)`.

The smallest latitude.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_ymin({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
46.8
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**Shapes that reach south of 46.85°**, a quick filter on the box before an exact test:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | values {name, south:st_ymin(g) < 46.85}"
```
```mdtest-output
{name:"Lac Saint-Charles",south:false}
{name:"Saint-François-de-l'Île-d'Orléans",south:false}
{name:"Rivière Saint-Charles",south:true}
{name:"Québec/Jean-Lesage station",south:true}
```

## st_xmax

```
st_xmax(g geometry) -> float64
```

PostGIS: `ST_XMax(box3d)`.

The largest longitude.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_xmax({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
-71.2
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**The width in degrees of longitude** of each area:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where st_dimension(g) == 2 | values {name, deg:round((st_xmax(g) - st_xmin(g)) * 1000) / 1000}"
```
```mdtest-output
{name:"Lac Saint-Charles",deg:0.03}
{name:"Saint-François-de-l'Île-d'Orléans",deg:0.08}
```

## st_ymax

```
st_ymax(g geometry) -> float64
```

PostGIS: `ST_YMax(box3d)`.

The largest latitude.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_ymax({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
46.85
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**The extent of the whole layer**, south to north, to frame a map:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | aggregate s:=min(st_ymin(g)), n:=max(st_ymax(g))"
```
```mdtest-output
{s:46.79,n:47.03}
```

## st_envelope

```
st_envelope(g geometry) -> Polygon | Point
```

PostGIS: `ST_Envelope(geom)`.

The bounding box as a polygon (a point is its own envelope).

Difference from PostGIS: the ring starts at (xmin ymin) and goes through (xmin ymax), as `ST_MakeEnvelope`; PostGIS gives the same ring, but a degenerate box (a vertical or horizontal line) is not reduced to a line here.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_envelope({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.3,46.85],[-71.2,46.85],[-71.2,46.8],[-71.3,46.8]]]}
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**The box of the lake**, as a polygon to draw or to cut a raster with:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where name == 'Lac Saint-Charles' | values st_astext(st_envelope(g))"
```
```mdtest-output
"POLYGON((-71.39 46.9,-71.39 46.94,-71.36 46.94,-71.36 46.9,-71.39 46.9))"
```

## st_expand

```
st_expand(g geometry, d number) -> Polygon
```

PostGIS: `ST_Expand(geom, d)`.

The bounding box grown by `d` degrees on every side.

Difference from PostGIS: `d` is in degrees (PostGIS `geometry`), not metres.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_expand(st_point(-71.2, 46.8), 0.01)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
{coordinates:[[[-71.21000000000001,46.79],[-71.21000000000001,46.809999999999995],[-71.19,46.809999999999995],[-71.19,46.79],[-71.21000000000001,46.79]]]}::Polygon
```

### Common uses

*Speed at scale: [Transformations](../../benchmarks.md#transformations) in Benchmarks.*

**A search box 0.01° around the station** (about 1.1 km north–south, 0.75 km east–west), for a first selection of nearby shapes:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'Point' | values st_astext(st_expand(g, 0.01))"
```
```mdtest-output
"POLYGON((-71.39 46.78,-71.39 46.8,-71.36999999999999 46.8,-71.36999999999999 46.78,-71.39 46.78))"
```

The box is in degrees: for a distance in metres, use [st_dwithin](st_measures.md#st_dwithin) after it.

## st_addbbox

```
st_addbbox(g geometry) -> geometry
```

PostGIS: `ST_AddBBox(geometry)`.

`g` with its member `bbox` (RFC 7946, section 5: `[west, south, east, north]`, with the least and greatest z
when a position has one), computed from its positions; a bbox it had is replaced.  An empty geometry and a Point
come back without one: a point is its own box.

Add the bbox once, when a layer is loaded (see [The Stored Bounding Box](#the-stored-bounding-box)).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_addbbox({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]],bbox:[-71.3,46.8,-71.2,46.9]}
```

## st_dropbbox

```
st_dropbbox(g geometry) -> geometry
```

PostGIS: `ST_DropBBox(geometry)`.

`g` without its bbox.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_dropbbox({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]],bbox:[-71.3,46.8,-71.2,46.9]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9],[-71.3,46.8]]]}
```

## st_hasbbox

```
st_hasbbox(g geometry) -> bool
```

PostGIS: `ST_HasBBox(geometry)`.

Whether `g` carries a bbox.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_hasbbox(st_addbbox(st_point(-71.2, 46.8))), st_hasbbox(st_addbbox(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
false
true
```

## Filter by Box, Then Refine

![Map of the municipalities of Estrie around Sherbrooke and a disc of 15 km: 101 municipalities whose box misses the box of the disc are rejected by four comparisons; 18 boxes meet it; of those, 4 municipalities do not meet the disc, and 14 do](../../images/maps/bbox-filter-estrie.svg)

<small>Data: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: geometry, code and name only; generalised by the server.</small>

**Filter by box, then refine.**  Four numbers per geometry, its box, answer most questions of the form "does it
come near?" with four comparisons; the exact test, which reads every edge, runs only on the few that are left.
Of the 119 municipalities of Estrie, 101 have a box that misses the box of a disc of 15 km around Sherbrooke; of
the 18 candidates, 4 do not meet the disc and 14 do.  The query of the first step, on the extract of `data/`:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  values {ring:[unnest _st_range(73) | values st_project(st_point(-71.89, 45.40), 15000.0, (this % 72) * 5.0 * pi() / 180.0).coordinates]}
  | values {w:{type:'Polygon', coordinates:[ring]}, side:'w'}
  | join (from '../../../../data/sda/estrie.jsonl') as {q, m} on true
  | values {box_meets:st_xmin(m.geometry) <= st_xmax(q.w) and st_xmax(m.geometry) >= st_xmin(q.w)
                      and st_ymin(m.geometry) <= st_ymax(q.w) and st_ymax(m.geometry) >= st_ymin(q.w)}
  | aggregate municipalities:=count() by box_meets | sort box_meets"
```
```mdtest-output
{box_meets:false,municipalities:101}
{box_meets:true,municipalities:18}
```

The exact test of two polygons is not a scalar here (`st_intersects` takes a point and a polygon): the map runs
it on the candidates with the DE-9IM matrix of each pair ([geo_de9im_staged](../operators/geo_de9im.md), read by
`geo9_intersects`).  For "within a distance" questions, `st_expand` grows the box first (by degrees: a
degree of latitude is about 111 km, a degree of longitude 78 km at 45.4° N), then
[st_dwithin](st_measures.md#st_dwithin) refines.  The prepared datasets of
the operators do the same at the scale of a layer: boxes and cells first, exact tests after (see
[Spatial Indexing the ADM Way](../../spatial-indexing.md) and [Joining on a Spatial Predicate](../../joins.md)).
The map is drawn by [`scripts/maps/bbox-estrie.sh`](../../scripts/maps/bbox-estrie.sh) (`sh
doc/book-spatial/src/scripts/maps/bbox-estrie.sh data map.svg` at the root of the repository).

## The Stored Bounding Box

A geometry may carry its bounding box in the member `bbox` that GeoJSON defines (RFC 7946, section 5), the field
`bbox?:BBox` of the named types (`type BBox = [float64]`, in `geo-types.spq`).  `st_addbbox` computes it; nothing
else in the library writes it.  Once a layer is loaded with its boxes, these functions read them:

| Functions | Pairs | What the box saves |
|---|---|---|
| `st_contains`, `st_within`, `st_covers`, `st_coveredby`, `st_intersects`, `st_disjoint` | a point and a polygon | a point outside the box is outside the polygon: no ring is read |
| `st_dwithin` | a point and a line or a polygon | a point farther than the distance from the box is farther from the geometry: no distance is computed |
| `st_xmin`, `st_ymin`, `st_xmax`, `st_ymax`, `st_envelope`, `st_expand` | one geometry | the bounds are read from the box, not from the positions |

For `st_dwithin`, the box is grown by the distance, with margins on the safe side: 1 degree of latitude counted as
110 000 m (it is never less than 110 574 m), and the margin in longitude computed on a sphere 1 % smaller than the
mean radius, at the latitude of the box farthest from the equator; above 89° of latitude, longitude is not tested.
These margins are in degrees: on projected coordinates (a coordinate beyond 360, see
[st_* measures](st_measures.md)), `st_dwithin` does not read the box and computes every distance.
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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -o $HOME/municipalities.bsup -c "
  from '$HOME/municipalities.json' | values {code, name, g:st_addbbox(g)}" &&
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/schools.json' | values {...this, k:0}
  | join (from '$HOME/municipalities.bsup' | values {...this, k:0}) as {S, M} on S.k = M.k
  | where st_contains(M.g, S.p)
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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]],bbox:[-74,45.4,-73.5,45.7]}, st_point(-71.25, 46.85)), st_xmin({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]],bbox:[-74,45.4,-73.5,45.7]})"
```
```mdtest-output
false
-74.
```

A box goes wrong when it is written by hand, when it comes from a file whose `bbox` does not match its coordinates,
or when a query changes the coordinates of a geometry and keeps the rest (`{...g, coordinates:…}`).  After such a
change, compute the box again with `st_addbbox`, or remove it with `st_dropbbox`.  The functions of the library that
build a geometry (`st_translate`, `st_affine`, `st_snaptogrid`, `st_multi`, …) return it without a box: their
results are right, but the predicates read every ring again until `st_addbbox` is run on them.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values {g:st_translate(st_addbbox(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)), 0.5, 0.0)} | values [st_hasbbox(g), st_hasbbox(st_addbbox(g))], st_xmin(st_addbbox(g))"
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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT id, st_xmin(g) AS xmin, st_xmax(g) AS xmax FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,xmin:-71.3,xmax:-71.2}
{id:2,xmin:-71.3,xmax:-71.2}
{id:3,xmin:-71.25,xmax:-71.25}
```

The point's box has no width (`xmin` = `xmax`), and the road has the same longitudes as the square: equal boxes do not
mean equal shapes.  An empty geometry gives the error `st: empty geometry` in its row, not a null; filter it out first
with [st_isempty](st_accessors.md#st_isempty).

## See also

- [geo_bbox](../functions/geo_geometry.md#geo_bbox), the same box for polygons as one record
- PostGIS [Bounding Box Functions](https://postgis.net/docs/reference.html#Bounding_Box_Functions)
