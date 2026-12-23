# geo_concavehull

*Multi-step operation (a driver script)*

concave hulls, as PostGIS `ST_ConcaveHull(geom, R)` (GEOS's algorithm, without holes)

## Synopsis

```
sh scripts/geo-concavehull.sh R INPUT OUTPUT
```
```
INPUT   {fid, geometry (Point to MultiPolygon, degrees)}, any format super reads; a GeometryCollection, or a
        geometry null or absent, empty, or not valid (not a geometry, an error stored in a typed layer), gives an
        error value as its geometry, in the order of fid with the hulls
OUTPUT  BSUP {fid, geometry}: a MultiPolygon on the 1e-7 degree grid; a LineString or a Point when the positions of
        the feature are aligned or fewer than 3
```

Library: `geo-concave.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-hull.spq`); the rings are
built by `geo-build.sh`.  `$SUPER` names the SuperDB binary, `$GEO_LIB` the library, `GEO_WORK=DIR` keeps the work
files, `GEO_CONCAVE_K` sets the number of neighbours per position (24 by default).

## Description

The Delaunay triangles of the positions of each feature are removed from the outside, the longest border edge first,
while that edge is at least the target length `R (max - min) + min` (over the edges of the triangulation), as long as
the hull stays one polygon without holes: a triangle goes when it has a single border edge and its third vertex is
not on the border.  `R = 1` gives the convex hull, `R = 0` the most concave hull.  Planar in degrees, as PostGIS on
`geometry`.

No loop is needed for the triangulation.  For each position, the Voronoi cell among its K nearest neighbours gives
the triangles at that corner.  The triangles that are not certain are checked against every position.  Around an
empty region (a ring of positions, a frame), the missing triangles join positions far apart: they come from the
Delaunay triangles of the positions on the border of the triangles found.  A triangulation is accepted only when it
covers the convex hull exactly; otherwise the feature is an error, never a wrong hull.

The erosion runs in rounds until nothing changes.  GEOS removes one triangle at a time; a round removes at once the
triangles whose border edge is longer than every other edge around them, so the order is GEOS's wherever it
matters.

Against GEOS on 30 random sets of 20 to 600 positions (uniform, clustered, an L, rings, C shapes, grids): with
`R = 0.2`, all 30 hulls are the same (`ST_Equals`).  With `R = 0`, 28 are the same; the other 2 are regular grids,
whose Delaunay triangulation is not unique (four positions on a circle): the diagonals chosen differ.  Many positions
in convex position (thousands on a circle) are slow: their Delaunay neighbours are far apart.

---

Ten places, and a line:

```mdtest-input places.json
{"fid":1,"geometry":{"type":"MultiPoint","coordinates":[[-71.30,46.80],[-71.26,46.80],[-71.26,46.84],[-71.22,46.84],[-71.22,46.80],[-71.18,46.80],[-71.18,46.88],[-71.30,46.88],[-71.24,46.87],[-71.29,46.83]]}}
{"fid":2,"geometry":{"type":"LineString","coordinates":[[-71.3,46.9],[-71.2,46.9]]}}
```

The most concave hull follows the notches; the line stays a line:

```mdtest-command dir=lib
sh ../scripts/geo-concavehull.sh 0 ~/places.json ~/h.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values {fid, wkt:st_astext(geometry)}" ~/h.bsup
```
```mdtest-output
{fid:1,wkt:"MULTIPOLYGON(((-71.3 46.8,-71.26 46.8,-71.22 46.8,-71.18 46.8,-71.22 46.84,-71.18 46.88,-71.24 46.87,-71.26 46.84,-71.3 46.88,-71.29 46.83,-71.3 46.8)))"}
{fid:2,wkt:"LINESTRING(-71.3 46.9,-71.2 46.9)"}
```

All ten positions are vertices of the hull, none left inside; the polygon is GEOS's `ConcaveHull` at 0 (the same
ring, run the other way).  R = 0 still gives one polygon without holes: a triangle whose third vertex is already on
the border stays.

---

With `R = 1`, the convex hull:

```mdtest-command dir=lib
sh ../scripts/geo-concavehull.sh 1 ~/places.json ~/h.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "where fid == 1 | values {points:len(geometry.coordinates[0][0]), km2:round(st_area(geometry) / 1000.0) / 1000.0}" ~/h.bsup
```
```mdtest-output
{points:7,km2:81.419}
```

The 7 positions are the 4 corners of the 0.12 by 0.08 degree rectangle, the closing one, and the two places on its
bottom side, (-71.26, 46.80) and (-71.22, 46.80): unlike [st_convexhull](../functions/st_hulls.md#st_convexhull),
which drops aligned positions, the hull keeps them, as GEOS does.

## See also

- [st_convexhull](../functions/st_hulls.md), the convex hull of one geometry
- [geo_voronoi, geo_delaunay](../operators/geo_voronoi.md), for the points of a layer
- PostGIS [ST_ConcaveHull](https://postgis.net/docs/ST_ConcaveHull.html)
