# st_* accessors

*Functions*

read the parts and properties of a geometry

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (include all four).  The examples run in the
`lib/` directory.  Geometries are GeoJSON values or typed ones, either form as an argument
(see [Types](../types.md) and [Queries on Typed Geometries](../typed-geometries.md)); the names are in
lower case only (`st_area`, not `ST_Area`): user functions of SuperSQL are case sensitive.

These functions read a geometry without changing it.  Indexes start at 1, as in PostGIS.

| Function | Returns |
|---|---|
| [`st_x`](#st_x) | float64 |
| [`st_y`](#st_y) | float64 |
| [`st_geometrytype`](#st_geometrytype) | string |
| [`st_dimension`](#st_dimension) | int64 |
| [`st_isempty`](#st_isempty) | bool |
| [`st_npoints`](#st_npoints) | int64 |
| [`st_numgeometries`](#st_numgeometries) | int64 |
| [`st_geometryn`](#st_geometryn) | geometry |
| [`st_exteriorring`](#st_exteriorring) | LineString |
| [`st_numinteriorrings`](#st_numinteriorrings) | int64 |
| [`st_interiorringn`](#st_interiorringn) | LineString |
| [`st_pointn`](#st_pointn) | Point |
| [`st_startpoint`](#st_startpoint) | Point |
| [`st_endpoint`](#st_endpoint) | Point |
| [`st_isclosed`](#st_isclosed) | bool |

## st_x

```
st_x(p Point) -> float64
```

PostGIS: `ST_X(point)`.

The longitude of a point; an error for any other geometry or an empty point.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_x(st_point(-71.2, 46.8))"
```
```mdtest-output
-71.2
```

## st_y

```
st_y(p Point) -> float64
```

PostGIS: `ST_Y(point)`.

The latitude of a point; an error for any other geometry or an empty point.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_y(st_point(-71.2, 46.8))"
```
```mdtest-output
46.8
```

## st_geometrytype

```
st_geometrytype(g geometry) -> string
```

PostGIS: `ST_GeometryType(geom)`.

The type, prefixed with `ST_`.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_geometrytype({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
"ST_Polygon"
```

## st_dimension

```
st_dimension(g geometry) -> int64
```

PostGIS: `ST_Dimension(geom)`.

0 for points, 1 for lines, 2 for polygons.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_dimension(st_point(0, 0)), st_dimension({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}), st_dimension({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[0,1,2]
```

## st_isempty

```
st_isempty(g geometry) -> bool
```

PostGIS: `ST_IsEmpty(geom)`.

True when the geometry has no position; for a GeometryCollection, when none of its members has one.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_isempty({type:'MultiPoint',coordinates:[]}), st_isempty(st_point(0, 0))]"
```
```mdtest-output
[true,false]
```

## st_npoints

```
st_npoints(g geometry) -> int64
```

PostGIS: `ST_NPoints(geom)`.

The number of positions, the closing position of each ring included; for a GeometryCollection, of all its members.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_npoints({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]})"
```
```mdtest-output
10
```

## st_numgeometries

```
st_numgeometries(g geometry) -> int64
```

PostGIS: `ST_NumGeometries(geom)`.

The number of parts of a Multi geometry, or of members of a GeometryCollection; 1 for a single geometry.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_numgeometries({type:'MultiPolygon',coordinates:[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]],[[[-71.1,46.8],[-71.0,46.8],[-71.0,46.9],[-71.1,46.8]]]]})"
```
```mdtest-output
2
```

## st_geometryn

```
st_geometryn(g geometry, n int) -> geometry
```

PostGIS: `ST_GeometryN(geom, n)`.

Part `n` of a Multi geometry, or member `n` of a GeometryCollection; a single geometry is its own part 1.  Out of range gives null; an `n` that is
not an integer (`1.0`) gives an error.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_geometryn({type:'MultiPolygon',coordinates:[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]],[[[-71.1,46.8],[-71.0,46.8],[-71.0,46.9],[-71.1,46.8]]]]}, 2)"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.1,46.8],[-71.,46.8],[-71.,46.9],[-71.1,46.8]]]}
```

## st_exteriorring

```
st_exteriorring(g Polygon) -> LineString
```

PostGIS: `ST_ExteriorRing(polygon)`.

The outer ring of a polygon, as a line; null for other types.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_exteriorring({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]}
```

## st_numinteriorrings

```
st_numinteriorrings(g Polygon) -> int64
```

PostGIS: `ST_NumInteriorRings(polygon)`.

The number of holes of a polygon; null for other types.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_numinteriorrings({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]})"
```
```mdtest-output
1
```

## st_interiorringn

```
st_interiorringn(g Polygon, n int) -> LineString
```

PostGIS: `ST_InteriorRingN(polygon, n)`.

Hole `n` of a polygon, as a line; null when there is no such hole.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_interiorringn({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]}, 1)"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]}
```

## st_pointn

```
st_pointn(g LineString, n int) -> Point
```

PostGIS: `ST_PointN(linestring, n)`.

Position `n` of a line; a negative `n` counts from the end (-1 is the last position).  Null when out of range or not a line.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_pointn({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 2), st_pointn({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, -1)]"
```
```mdtest-output
[{type:"Point",coordinates:[-71.25,46.85]},{type:"Point",coordinates:[-71.2,46.8]}]
```

## st_startpoint

```
st_startpoint(g LineString) -> Point
```

PostGIS: `ST_StartPoint(geom)`.

The first position of a line.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_startpoint({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
{type:"Point",coordinates:[-71.3,46.8]}
```

## st_endpoint

```
st_endpoint(g LineString) -> Point
```

PostGIS: `ST_EndPoint(geom)`.

The last position of a line.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_endpoint({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
{type:"Point",coordinates:[-71.2,46.8]}
```

## st_isclosed

```
st_isclosed(g geometry) -> bool
```

PostGIS: `ST_IsClosed(geom)`.

True when every line or ring ends where it starts; true for points; for a GeometryCollection, when all its members are closed.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_isclosed({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}), st_isclosed({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[false,true]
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
  SELECT id, st_geometrytype(g) AS type, st_npoints(g) AS n, st_dimension(g) AS dim FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,type:"ST_Polygon",n:5,dim:2}
{id:2,type:"ST_LineString",n:3,dim:1}
{id:3,type:"ST_Point",n:1,dim:0}
```

`n` counts the closing position of the ring, so the four-cornered square gives 5.  The dimension follows the type, not
the content: an empty polygon gives `n` 0 and `dim` 2.

## See also

- [constructors](st_constructors.md), [bounding box](st_bbox.md)
- PostGIS [Geometry Accessors](https://postgis.net/docs/reference.html#Geometry_Accessors)
