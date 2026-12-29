# st_* editors

*Functions*

change the positions of a geometry

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (include all four).  The examples run in the
`lib/` directory.  Geometries are GeoJSON values or typed ones, either form as an argument
(see [Types](../types.md) and [Queries on Typed Geometries](../typed-geometries.md)); the names are in
lower case only (`spatial.area`, not `ST_Area`): user functions of SuperSQL are case sensitive.

These functions return a new geometry of the same type.

| Function | Returns |
|---|---|
| [`spatial.force2d`](#spatialforce2d) | geometry |
| [`spatial.flipcoordinates`](#spatialflipcoordinates) | geometry |
| [`spatial.reverse_geom`](#spatialreverse_geom) | geometry |

## spatial.force2d

```
spatial.force2d(g geometry) -> geometry
```

PostGIS: `ST_Force2D(geom)`.

Drops any third value (altitude) of every position; a GeometryCollection member by member.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.force2d({type:'LineString',coordinates:[[-71.3,46.8,120.],[-71.2,46.9,80.]]})"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.3,46.8],[-71.2,46.9]]}
```

## spatial.flipcoordinates

```
spatial.flipcoordinates(g geometry) -> geometry
```

PostGIS: `ST_FlipCoordinates(geom)`.

Swaps x and y in every position (latitude, longitude to longitude, latitude); a GeometryCollection member by member.
Use it to repair data written in the other order.  It is not a change of reference system: the numbers trade
places, nothing is projected (for that, see [spatial.transform](st_transform.md)).

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.flipcoordinates(spatial.point(46.8, -71.2))"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-71.2,46.8]}::spatial.Point
```

## spatial.reverse_geom

```
spatial.reverse_geom(g geometry) -> geometry
```

PostGIS: `ST_Reverse(geom)`.

Reverses the order of the positions of each line or ring; points are returned as is; a GeometryCollection member by member.

Example:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.reverse_geom({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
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
super -static -s -c "import spatial
  SELECT id, spatial.reverse_geom(g).coordinates AS reversed FROM '$HOME/places.json' WHERE id = 2"
```
```mdtest-output
{id:2,reversed:[[-71.2,46.8],[-71.25,46.85],[-71.3,46.8]]}
```

Only the order of the positions changes: the length and the shape are the same.  On the square (id 1), the ring
would turn clockwise, against the winding of RFC 7946 (outer rings counter-clockwise).

## See also

- PostGIS [Geometry Editors](https://postgis.net/docs/reference.html#Geometry_Editors)
