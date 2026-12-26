# st_* sphere distance, closest point

*Functions*

distances on the sphere, nearest points

| At a glance | |
|---|---|
| Input | a point and any geometry, GeoJSON or typed |
| Output | `st_distancesphere`: float64; `st_closestpoint`: a Point; `st_shortestline`: a LineString |
| Units | longitude and latitude: metres, on a sphere (`st_distancesphere`, 0.2 % short between Québec City and Montréal against the ellipsoid); projected coordinates: the units of the projection, in the plane |
| Edge cases | two lines or two polygons: an error that points to the operators |
| Limitations | a point against a line or a polygon reads every edge |
| Related | [st_distance](st_measures.md#st_distance) on the ellipsoid, [geo_point_distance](../operators/geo_measures.md#geo_point_distance) for whole layers |

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (include all five).  The examples run in the
`lib/` directory.

`st_distancesphere` measures on the sphere, as PostGIS (the other measures of this library are on the WGS 84
ellipsoid: [st_distance](st_measures.md#st_distance)).  Like `st_distance`, these functions take a point against any
geometry; two lines or two polygons give an error (geometry × geometry belongs to the operators).

Performance: a point against a line or a polygon reads every edge of the geometry, which is fine for a few
geometries or a few thousand rows (measures in [Benchmarks](../../benchmarks.md#measures)); for every point of a
layer against every polygon of another, use the [operators](../operators/geo_measures.md).

| Function | Returns |
|---|---|
| [`st_distancesphere`](#st_distancesphere) | float64 |
| [`st_closestpoint`](#st_closestpoint) | Point |
| [`st_shortestline`](#st_shortestline) | LineString |

The common uses below read a stretch of the Saint-Charles river, drawn roughly as a line, and points near it:

```mdtest-input riviere.json
{"name":"Rivière Saint-Charles","g":{"type":"LineString","coordinates":[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}}
```
```mdtest-input points.json
{"id":1,"kind":"school","lon":-71.30,"lat":46.835}
{"id":2,"kind":"school","lon":-71.28,"lat":46.85}
{"id":3,"kind":"contaminated site","lon":-71.2905,"lat":46.8305}
{"id":4,"kind":"contaminated site","lon":-71.26,"lat":46.835}
```

## st_distancesphere

```
st_distancesphere(a geometry, b geometry) -> float64
```

PostGIS: `ST_DistanceSphere(geomA, geomB)`.

Metres on the sphere of radius (2a + b) / 3 = 6 371 008.7714 m (PostGIS's radius for SRID 4326); edges are great-circle arcs; a point inside a polygon is at 0.

Performance: two points cost about as much as `st_distance`; a point against a line or a polygon is slow on many
rows (see above and [Benchmarks](../../benchmarks.md#measures)).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values [st_distancesphere(st_point(-71.2, 46.8), st_point(-71.3, 46.9)), st_distancesphere(st_point(-71.25, 46.95), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}), st_distancesphere(st_point(-71.25, 46.85), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[13471.288538459905,5558.543703293481,0.]
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**A quick ranking of the points by distance to the river**, on the sphere (within about 0.3 % of the ellipsoid, enough to rank):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -static -s -c "SELECT p.id, round(st_distancesphere(st_point(p.lon, p.lat), r.g)) AS sphere, round(st_distance(st_point(p.lon, p.lat), r.g)) AS ellipsoid FROM '$HOME/points.json' AS p CROSS JOIN '$HOME/riviere.json' AS r ORDER BY sphere"
```
```mdtest-output
{id:3,sphere:39.,ellipsoid:39.}
{id:1,sphere:261.,ellipsoid:261.}
{id:4,sphere:1305.,ellipsoid:1306.}
{id:2,sphere:2350.,ellipsoid:2350.}
```

## st_closestpoint

```
st_closestpoint(a geometry, b geometry) -> Point
```

PostGIS: `ST_ClosestPoint(geomA, geomB)`.

The point of `a` nearest to `b`, when one of them is a point.  Edges are taken as great-circle arcs (as PostGIS on `geography`); a point inside a polygon is its own closest point.  The edge models differ between functions: `st_closestpoint` and [st_linelocatepoint](st_lines.md) take great-circle arcs, [st_distance](st_measures.md) and the predicates take straight segments in longitude and latitude, and areas take geodesics.  On a long edge the models part, so the closest point can lie slightly off the boundary that the predicates see.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_closestpoint({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, st_point(-71.25, 46.9)), st_closestpoint({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.95))"
```
```mdtest-output
{type:"Point",coordinates:[-71.25,46.85]}
{type:"Point",coordinates:[-71.25,46.900010884325475]}
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**Where on the river is a contaminated site closest?**  The place to sample the water downstream of site 3:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "from '$HOME/points.json' | where id == 3 | cross join (from '$HOME/riviere.json') as {p, r} | values st_astext(st_closestpoint(r.g, st_point(p.lon, p.lat)))"
```
```mdtest-output
"POINT(-71.290676758414 46.83016933645202)"
```

## st_shortestline

```
st_shortestline(a geometry, b geometry) -> LineString
```

PostGIS: `ST_ShortestLine(geomA, geomB)`.

The line from `st_closestpoint(a, b)` to `st_closestpoint(b, a)`.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_shortestline(st_point(-71.25, 46.95), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[-71.25,46.95],[-71.25,46.900010884325475]]}::LineString
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**Draw the line from each school to the river** on the map, with its length:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "from '$HOME/points.json' | where kind == 'school' | cross join (from '$HOME/riviere.json') as {p, r} | values {id:p.id, line:st_astext(st_shortestline(st_point(p.lon, p.lat), r.g)), m:round(st_length(st_shortestline(st_point(p.lon, p.lat), r.g)))}"
```
```mdtest-output
{id:1,line:"LINESTRING(-71.3 46.835,-71.30117767163998 46.83279619552728)",m:261.}
{id:2,line:"LINESTRING(-71.28 46.85,-71.29061324458192 46.830153444427324)",m:2350.}
```
