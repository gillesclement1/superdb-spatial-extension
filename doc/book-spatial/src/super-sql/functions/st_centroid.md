# st_centroid

*Function*

the centre of mass of a geometry

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (include all four).  The examples run in the
`lib/` directory.  Geometries are GeoJSON values or typed ones, either form as an argument
(see [Types](../types.md) and [Queries on Typed Geometries](../typed-geometries.md)); the names are in
lower case only (`st_area`, not `ST_Area`): user functions of SuperSQL are case sensitive.

The centroid is the balance point of a shape.  It need not lie on the shape: the centroid of a crescent, of a ring
of land around a lake, or of a polygon with a large hole can fall outside it (the example below).  For a point
guaranteed inside a polygon, to place a label or to locate the polygon, use
[geo_point_on_surface](../operators/geo_point_on_surface.md).

The centroid is computed in the plane of longitude and latitude, as PostGIS on `geometry` (GEOS): on real
polygons it agrees with GEOS within 1e-11 degree.

| Function | Returns |
|---|---|
| [`st_centroid`](#st_centroid) | Point |

## st_centroid

```
st_centroid(g geometry) -> Point
```

PostGIS: `ST_Centroid(geom)`.

The centroid of the parts of highest dimension: weighted by area for polygons (holes subtracted, whatever the
winding), by length for lines (the midpoints of the segments), the mean of the positions for points.  A polygon of
zero area falls back to its rings as lines, a line of zero length to its positions; an empty geometry gives null.
Each ring is summed from its first position, which keeps the digits of small polygons far from the origin.

Difference from PostGIS: planar, as on `geometry`; PostGIS on `geography` uses a spherical centroid.  For a line of zero length or a polygon of zero area, GEOS (and this function) falls back.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_centroid({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]}), st_centroid({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})]"
```
```mdtest-output
[{type:"Point",coordinates:[-71.24999999999999,46.849999999999994]},{type:"Point",coordinates:[-71.25000000000001,46.825]}]
```

The hole is centred in the square, so the centroid is the centre of the square, which lies in the hole.  The line's
two segments have the same length, so its centroid is the mean of their midpoints, (-71.275, 46.825) and
(-71.225, 46.825), below the apex at 46.85: neither centroid is on its geometry.

## In SQL

The same functions in a SQL query, on this file:

```mdtest-input places.json
{"id":1,"name":"square","g":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"id":2,"name":"road","g":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}}
{"id":3,"name":"stop","g":{"type":"Point","coordinates":[-71.25,46.85]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT id, st_centroid(g).coordinates AS c FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,c:[-71.25,46.849999999999994]}
{id:2,c:[-71.25000000000001,46.825]}
{id:3,c:[-71.25,46.85]}
```

Without its hole the square gives -71.25 exactly, where the example above gave -71.24999999999999: the last digit
depends on the sums, so compare centroids with a tolerance, not for equality.

## See also

- [geo_point_on_surface](../operators/geo_point_on_surface.md), a point surely inside each polygon
- PostGIS [ST_Centroid](https://postgis.net/docs/ST_Centroid.html)
