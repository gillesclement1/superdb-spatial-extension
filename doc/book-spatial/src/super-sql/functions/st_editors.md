# st_* editors

*Functions*

change the positions of a geometry

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (include all four).  The examples run in the
`lib/` directory.  Geometries are GeoJSON values or typed ones, either form as an argument
(see [Types](../types.md) and [Queries on Typed Geometries](../typed-geometries.md)); the names are in
lower case only (`st_area`, not `ST_Area`): user functions of SuperSQL are case sensitive.

These functions return a new geometry of the same type.

| Function | Returns |
|---|---|
| [`st_force2d`](#st_force2d) | geometry |
| [`st_flipcoordinates`](#st_flipcoordinates) | geometry |
| [`st_reverse`](#st_reverse) | geometry |

## st_force2d

```
st_force2d(g geometry) -> geometry
```

PostGIS: `ST_Force2D(geom)`.

Drops any third value (altitude) of every position; a GeometryCollection member by member.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_force2d({type:'LineString',coordinates:[[-71.3,46.8,120.],[-71.2,46.9,80.]]})"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.3,46.8],[-71.2,46.9]]}
```

## st_flipcoordinates

```
st_flipcoordinates(g geometry) -> geometry
```

PostGIS: `ST_FlipCoordinates(geom)`.

Swaps x and y in every position (latitude, longitude to longitude, latitude); a GeometryCollection member by member.
Use it to repair data written in the other order.  It is not a change of reference system: the numbers trade
places, nothing is projected (for that, see [st_transform](st_transform.md)).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_flipcoordinates(st_point(46.8, -71.2))"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.2,46.8]}::Point
```

## st_reverse

```
st_reverse(g geometry) -> geometry
```

PostGIS: `ST_Reverse(geom)`.

Reverses the order of the positions of each line or ring; points are returned as is; a GeometryCollection member by member.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_reverse({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.2,46.8],[-71.25,46.85],[-71.3,46.8]]}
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
  SELECT id, st_reverse(g).coordinates AS reversed FROM '$HOME/places.json' WHERE id = 2"
```
```mdtest-output
{id:2,reversed:[[-71.2,46.8],[-71.25,46.85],[-71.3,46.8]]}
```

Only the order of the positions changes: the length and the shape are the same.  On the square (id 1), the ring
would turn clockwise, against the winding of RFC 7946 (outer rings counter-clockwise).

## See also

- PostGIS [Geometry Editors](https://postgis.net/docs/reference.html#Geometry_Editors)
