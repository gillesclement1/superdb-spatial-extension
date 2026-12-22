# st_* sphere distance, closest point

*Functions*

distances on the sphere, nearest points

Library: `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (include all four).  The examples run in the
`lib/` directory.

`st_distancesphere` measures on the sphere, as PostGIS (the other measures of this library are on the WGS 84
ellipsoid: [st_distance](st_measures.md#st_distance)).  Like `st_distance`, these functions take a point against any
geometry; two lines or two polygons give an error (geometry × geometry belongs to the operators).

Performance: a point against a line or a polygon reads every edge of the geometry with great-circle vector
algebra in SuperSQL.  On 50 000 points, each against a municipal boundary of about 230 edges, `st_distancesphere`
took 11.5 s (SpatiaLite's planar `ST_Distance`: 0.4 s), `st_closestpoint` and `st_shortestline` 19 s (SpatiaLite's
planar functions: 2.2 s).  That is fine for a few geometries or a few thousand rows; for every point of a layer
against every polygon of another, use the [operators](../operators/geo_measures.md).

| Function | Returns |
|---|---|
| [`st_distancesphere`](#st_distancesphere) | float64 |
| [`st_closestpoint`](#st_closestpoint) | Point |
| [`st_shortestline`](#st_shortestline) | LineString |

## st_distancesphere

```
st_distancesphere(a geometry, b geometry) -> float64
```

PostGIS: `ST_DistanceSphere(geomA, geomB)`.

Metres on the sphere of radius (2a + b) / 3 = 6 371 008.7714 m (PostGIS's radius for SRID 4326); edges are great-circle arcs; a point inside a polygon is at 0.

Performance: two points cost about as much as `st_distance` (1 M pairs in 2 s, about 5× DuckDB's
`ST_Distance_Sphere` once SuperDB's start-up is taken off); a point against a line or a polygon is slow on many rows
(see above).

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values [st_distancesphere(st_point(-71.2, 46.8), st_point(-71.3, 46.9)), st_distancesphere(st_point(-71.25, 46.95), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}), st_distancesphere(st_point(-71.25, 46.85), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[13471.288538459905,5558.543703293481,0.]
```

## st_closestpoint

```
st_closestpoint(a geometry, b geometry) -> Point
```

PostGIS: `ST_ClosestPoint(geomA, geomB)`.

The point of `a` nearest to `b`, when one of them is a point.  Edges are taken as great-circle arcs (as PostGIS on `geography`); a point inside a polygon is its own closest point.  The edge models differ between functions: `st_closestpoint` and [st_linelocatepoint](st_lines.md) take great-circle arcs, [st_distance](st_measures.md) and the predicates take straight segments in longitude and latitude, and areas take geodesics.  On a long edge the models part, so the closest point can lie slightly off the boundary that the predicates see.

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_closestpoint({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, st_point(-71.25, 46.9)), st_closestpoint({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.95))"
```
```mdtest-output
{type:"Point",coordinates:[-71.25,46.85]}
{type:"Point",coordinates:[-71.25,46.900010884325475]}
```

## st_shortestline

```
st_shortestline(a geometry, b geometry) -> LineString
```

PostGIS: `ST_ShortestLine(geomA, geomB)`.

The line from `st_closestpoint(a, b)` to `st_closestpoint(b, a)`.

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_shortestline(st_point(-71.25, 46.95), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.25,46.95],[-71.25,46.900010884325475]]}
```
