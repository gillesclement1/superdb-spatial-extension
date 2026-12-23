# st_* predicates

*Functions*

point × point and point × polygon relations, for one point at a time

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (include all four).  The examples run in the
`lib/` directory.  Geometries are GeoJSON values or typed ones, either form as an argument
(see [Types](../types.md) and [Queries on Typed Geometries](../typed-geometries.md)); the names are in
lower case only (`st_area`, not `ST_Area`): user functions of SuperSQL are case sensitive.

Use them to test one point against a polygon or another point: is this address in this municipality?  They take
a Point and a Point, or a Point and a Polygon or MultiPolygon.  An empty Polygon or MultiPolygon gives null against a
point (`st_intersects`, `st_disjoint`, `st_contains` and `st_covers` of the polygon, `st_within` and `st_coveredby` of
the point); `st_contains` and `st_covers` of a point by a polygon are false, empty or not.  Any other pair gives an
error: a line, a MultiPoint, a GeometryCollection or two polygons give `st: only point x point and point x
polygon here…`, an empty Point `st: empty geometry` and a null value `st: null geometry`, as the measures.

The predicates are exact on rounded coordinates: coordinates are rounded to 1e-7 degree (about 1 cm) and the
point-in-polygon test (crossing number over every ring) runs on integers in `int64`.  A point on the boundary is
reported as such.  Two points closer than the grid step are the same point: `st_intersects` of two points 1e-9
degree apart is true.  They
are planar in longitude and latitude, as PostGIS on `geometry`.

They are scalars for one point against one polygon: each call reads every edge of the polygon.  A pair of polygons gives an error that points to the operators
([geo_de9im_staged](../operators/geo_de9im.md)).  For whole layers use [geo_locate](../operators/geo_locate.md).

In a native `join`, `on st_within(P.p, M.g)` works but is a nested loop: every point is tested against every
polygon.  Putting a test on the bounding boxes in the `on` condition first (see [geo_bbox](../functions/geo_geometry.md#geo_bbox))
leaves only the candidate pairs for the exact test.

| Function | Returns |
|---|---|
| [`st_intersects`](#st_intersects) | bool |
| [`st_disjoint`](#st_disjoint) | bool |
| [`st_contains`](#st_contains) | bool |
| [`st_within`](#st_within) | bool |
| [`st_covers`](#st_covers) | bool |
| [`st_coveredby`](#st_coveredby) | bool |
| [`st_containsproperly`](#st_containsproperly) | bool |
| [`st_relatematch`](#st_relatematch) | bool |

## st_intersects

```
st_intersects(a geometry, b geometry) -> bool
```

PostGIS: `ST_Intersects(geomA, geomB)`.

True when the point is inside the polygon or on its boundary (or the two points are equal).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_intersects({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.85)), st_intersects({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.2, 46.85))]"
```
```mdtest-output
[true,true]
```

## st_disjoint

```
st_disjoint(a geometry, b geometry) -> bool
```

PostGIS: `ST_Disjoint(geomA, geomB)`.

`not st_intersects(a, b)`.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_disjoint({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.1, 46.85))"
```
```mdtest-output
true
```

## st_contains

```
st_contains(a geometry, b geometry) -> bool
```

PostGIS: `ST_Contains(geomA, geomB)`.

True when point `b` is in the interior of polygon `a`: false on the boundary, as in OGC and PostGIS.  A point never contains a polygon.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.85)), st_contains({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.2, 46.85))]"
```
```mdtest-output
[true,false]
```

## st_within

```
st_within(a geometry, b geometry) -> bool
```

PostGIS: `ST_Within(geomA, geomB)`.

`st_contains(b, a)`.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_within(st_point(-71.25, 46.85), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
true
```

## st_covers

```
st_covers(a geometry, b geometry) -> bool
```

PostGIS: `ST_Covers(geomA, geomB)`.

True when point `b` is in polygon `a` or on its boundary.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_covers({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.2, 46.85))"
```
```mdtest-output
true
```

## st_coveredby

```
st_coveredby(a geometry, b geometry) -> bool
```

PostGIS: `ST_CoveredBy(geomA, geomB)`.

`st_covers(b, a)`.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_coveredby(st_point(-71.2, 46.85), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
true
```

## st_containsproperly

```
st_containsproperly(a geometry, b geometry) -> bool
```

PostGIS: `ST_ContainsProperly(geomA, geomB)`.

For a point, the same as `st_contains`: the point is in the interior.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_containsproperly({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, st_point(-71.25, 46.85))"
```
```mdtest-output
true
```

## st_relatematch

```
st_relatematch(im string, pattern string) -> bool
```

PostGIS: `ST_RelateMatch(matrix, pattern)`.

True when the DE-9IM matrix `im` matches `pattern` (characters `T`, `F`, `*`, `0`, `1`, `2`), for instance on the output of [geo_de9im_staged](../operators/geo_de9im.md).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_relatematch('212101212', 'T*T***T**'), st_relatematch('FF2F11212', 'T********')]"
```
```mdtest-output
[true,false]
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
  SELECT id, st_intersects(g, st_point(-71.25, 46.85)) AS meets FROM '$HOME/places.json' WHERE id <> 2 ORDER BY id"
```
```mdtest-output
{id:1,meets:true}
{id:3,meets:true}
```

The `WHERE` leaves out the road: a line against a point is not a supported pair, and its row would carry the error
`st: only point x point and point x polygon here…` rather than stop the query.  The stop is the tested point itself,
and two equal points intersect.

## See also

- [geo_locate](../operators/geo_locate.md), [geo_de9im_staged](../operators/geo_de9im.md)
- PostGIS [Spatial Relationships](https://postgis.net/docs/reference.html#Spatial_Relationships)
