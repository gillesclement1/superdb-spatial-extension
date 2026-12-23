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
