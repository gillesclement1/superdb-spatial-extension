# Hulls and Enclosing Shapes

*Functions and an operator*

the convex hull, the smallest enclosing circle, the smallest rectangle of any orientation, the largest circle inside
a polygon

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-hull.spq`.  The examples run in the
`lib/` directory.  All five are planar, in degrees, as PostGIS on `geometry` in EPSG:4326.

| Name | Kind | Returns |
|---|---|---|
| [`st_convexhull`](#st_convexhull) | function | Polygon, LineString or Point |
| [`st_minimumboundingradius`](#st_minimumboundingradius-st_minimumboundingcircle) | function | `{center: Point, radius}` |
| [`st_minimumboundingcircle`](#st_minimumboundingradius-st_minimumboundingcircle) | function | Polygon |
| [`st_orientedenvelope`](#st_orientedenvelope) | function | Polygon, LineString or Point |
| [`geo_maximum_inscribed_circle`](#geo_maximum_inscribed_circle) | operator | `{fid, center, nearest, radius}` |

## st_convexhull

```
st_convexhull(g geometry) -> Polygon | LineString | Point
```

PostGIS: `ST_ConvexHull(geom)`.

The smallest convex polygon holding every position of the geometry, on the 1e-7 degree grid.  The positions far
inside are dropped first (Akl–Toussaint: those inside the polygon of the extreme points in 16 directions); each
position left is a vertex of the hull when no pair of others around it leaves it inside (an exact cross product on
integers).  Aligned positions give a LineString, a single one a Point.  On random sets of up to 2,000 points, the
hull is the one of GEOS; GEOS sometimes keeps a vertex that is aligned with its neighbours to 1e-17.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "values st_convexhull({type:'MultiPoint',coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.25,46.85],[-71.2,46.9],[-71.3,46.9],[-71.22,46.82]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}
```

## st_minimumboundingradius, st_minimumboundingcircle

```
st_minimumboundingradius(g geometry) -> {center: Point, radius: float64}
st_minimumboundingcircle(g geometry, q int64) -> Polygon
```

PostGIS: `ST_MinimumBoundingRadius(geom)`, `ST_MinimumBoundingCircle(geom, q)`.

The smallest circle holding the geometry, its radius in degrees.  Only vertices of the hull can touch it; of those,
the ones that are too near the middle of the farthest pair to matter are dropped, and the circles through two or
three of the others are tried: the smallest that holds them all is the answer (no loop is needed, which Welzl's
algorithm uses).  `st_minimumboundingcircle` draws it with `4 q` sides (PostGIS uses 48 by default).  Against
Welzl's algorithm on 60 random sets: the same circle within 1e-11 relative.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "values st_minimumboundingradius({type:'LineString',coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.25,46.9]]})"
```
```mdtest-output
{center:{type:"Point",coordinates:[-71.25,46.8375]},radius:0.06249999999999912}
```

The triangle has no obtuse angle, so the circle passes through all three positions (radius 0.0625, to the last
digits).  The radius is in degrees: at this latitude a degree of longitude is about 0.68 of a degree of latitude,
so on the ground the shape is not a circle.

## st_orientedenvelope

```
st_orientedenvelope(g geometry) -> Polygon | LineString | Point
```

PostGIS: `ST_OrientedEnvelope(geom)`.

The rectangle of smallest area, of any orientation, holding the geometry.  One of its sides lies on an edge of the
hull, so each edge of the hull is tried.  Against GEOS on 45 random sets: the same area within 3e-10 relative.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "values st_orientedenvelope({type:'MultiPoint',coordinates:[[0,0],[2,2],[3,1],[1,-1]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[0.,0.],[0.9999999999999998,-0.9999999999999998],[2.999999999999999,0.9999999999999998],[1.9999999999999996,1.9999999999999996],[0.,0.]]]}
```

The four positions are the corners of a rectangle at 45° (sides √2 and 2√2), so the envelope is that rectangle,
of area 4 against 9 for the bounding box; the digits off by about 1e-16 come from the rotation.

## geo_maximum_inscribed_circle

```
geo_maximum_inscribed_circle
```
```
input:  {fid, geometry (Polygon or MultiPolygon)}
output: {fid, center: Point, nearest: Point, radius: float64}
```

PostGIS: `ST_MaximumInscribedCircle(geom)`.

The largest circle inside the polygon: its centre is the point farthest from the boundary (holes included), a good
place for a label; `nearest` is the point of the boundary that limits it.  As in GEOS (the "polylabel" method),
square cells cover the polygon's box and are refined: each of 12 rounds keeps the cells that could still hold a
better centre and cuts them in four.  The centre is then within the box's size / 4,000 of the best one; GEOS's
default tolerance is the box / 1,000.  On the 41 boroughs of Québec, the radius is that of GEOS (with a tolerance of
1e-5 degree) within 4e-4 relative, 6e-5 on average.  An operator rather than a function, because the rounds work on many cells at
once.  A null or empty geometry gives no row; a value that is not a valid geometry, or another kind, the row with
the error `{message, on}` in `center`, `nearest` and `radius`.  `center` and `nearest` have the form of the argument
(GeoJSON for a GeoJSON polygon, typed for a typed one).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-hull.spq -s -c "values {fid:1, geometry:{type:'Polygon', coordinates:[[[0,0],[4,0],[4,2],[0,2],[0,0]]]}} | geo_maximum_inscribed_circle | values {fid, center:center.coordinates, radius}"
```
```mdtest-output
{fid:1,center:[3.0001220703125,1.0001220703125],radius:0.9998779296875}
```

Any centre on the middle line between x = 1 and x = 3 would do; the radius is within the tolerance of 1.

## See also

- [st_centroid](st_centroid.md), [geo_point_on_surface](../operators/geo_point_on_surface.md)
- [geo_makevalid](../multi-step/geo_makevalid.md), the repair of invalid polygons
- PostGIS [ST_ConvexHull](https://postgis.net/docs/ST_ConvexHull.html),
  [ST_MinimumBoundingCircle](https://postgis.net/docs/ST_MinimumBoundingCircle.html),
  [ST_OrientedEnvelope](https://postgis.net/docs/ST_OrientedEnvelope.html),
  [ST_MaximumInscribedCircle](https://postgis.net/docs/ST_MaximumInscribedCircle.html)
