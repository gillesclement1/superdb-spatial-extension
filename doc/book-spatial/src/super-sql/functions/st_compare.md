# Comparing Two Geometries

*Functions*

the Hausdorff distance, the largest distance and the longest line between two geometries

Library: `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-compare.spq` (in this order).  The examples run in
the `lib/` directory.  Planar, in the units of the coordinates (degrees), as PostGIS on `geometry` in EPSG:4326.
They compare every vertex of one geometry with the other: O(n m) for n and m positions, for geometries of up to a
few thousand positions each.

| Function | Returns |
|---|---|
| [`st_hausdorffdistance`](#st_hausdorffdistance) | float64 |
| [`st_maxdistance`](#st_maxdistance-st_longestline) | float64 |
| [`st_longestline`](#st_maxdistance-st_longestline) | LineString |

## st_hausdorffdistance

```
st_hausdorffdistance(a geometry, b geometry) -> float64
```

PostGIS: `ST_HausdorffDistance(a, b)`.

How far apart two shapes are at worst: the largest distance from a vertex of either geometry to the linework of the
other (GEOS's discrete Hausdorff distance; a vertex inside a polygon is measured to its rings, as GEOS does).  The
densified form, `ST_HausdorffDistance(a, b, densifyFrac)`, is not provided.  Against GEOS on 39 pairs of polygons and
lines: the same value.

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-compare.spq -s -c "values st_hausdorffdistance({type:'LineString',coordinates:[[0,0],[2,0]]}, {type:'LineString',coordinates:[[0,1],[1,2],[2,1]]})"
```
```mdtest-output
2.
```

## st_maxdistance, st_longestline

```
st_maxdistance(a geometry, b geometry) -> float64
st_longestline(a geometry, b geometry) -> LineString
```

PostGIS: `ST_MaxDistance(a, b)`, `ST_LongestLine(a, b)`.

The largest distance between a point of `a` and a point of `b` (always reached at vertices), and the line between
those two points, from `a` to `b`.  Against GEOS on the same 39 pairs: within 7e-18 degree.

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-compare.spq -s -c "values {d:st_maxdistance(st_point(-71.2, 46.8), st_makeenvelope(-71.3, 46.7, -71.25, 46.75)), l:st_longestline(st_point(-71.2, 46.8), st_makeenvelope(-71.3, 46.7, -71.25, 46.75))}"
```
```mdtest-output
{d:0.14142135623730148,l:{type:"LineString",coordinates:[[-71.2,46.8],[-71.3,46.7]]}}
```

## See also

- [st_distance, st_dwithin](st_measures.md), the shortest distance, in metres on the ellipsoid
- [Sphere distance and closest point](st_closest.md), `st_shortestline`
- PostGIS [ST_HausdorffDistance](https://postgis.net/docs/ST_HausdorffDistance.html),
  [ST_MaxDistance](https://postgis.net/docs/ST_MaxDistance.html), [ST_LongestLine](https://postgis.net/docs/ST_LongestLine.html)
