# st_* affine transformations, grid, clip

*Functions*

move, scale, rotate, snap to a grid, clip by a box

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (include all five).  The examples run in the
`lib/` directory.

These functions work in the plane of the coordinates, in their units: degrees for longitude and latitude (as
PostGIS on `geometry` 4326), metres for a projection such as Québec Lambert.  A degree is not a fixed distance: a
degree of latitude is about 111 km, a degree of longitude about 76 km at 46.8° N and less to the north.  Each
rewrites every position (measures in [Benchmarks](../../benchmarks.md#transformations)), and returns the geometry without
a bounding box: run [st_addbbox](st_bbox.md#st_addbbox) on the result to store a new one (see
[The Box Is Trusted](st_bbox.md#the-box-is-trusted)).

| Function | Returns |
|---|---|
| [`st_snaptogrid`](#st_snaptogrid) | geometry |
| [`st_translate`](#st_translate) | geometry |
| [`st_scale`](#st_scale) | geometry |
| [`st_rotate`](#st_rotate) | geometry |
| [`st_affine`](#st_affine) | geometry |
| [`st_clipbybox2d`](#st_clipbybox2d) | geometry |

## st_snaptogrid

```
st_snaptogrid(g geometry, size float64) -> geometry
st_snaptogrid_xy(g geometry, sizex float64, sizey float64) -> geometry
st_snaptogrid_origin(g geometry, originx float64, originy float64, sizex float64, sizey float64) -> geometry
```

PostGIS: `ST_SnapToGrid` (its three forms).

Every position rounded to the grid (half to even, as PostGIS), then repeated positions removed; `size` is in the
units of the coordinates (0.0001 degree is about 11 m north–south).  This lowers the precision of the geometry: it
can move edges, merge vertices and erase small features (the example below); a line left with fewer than 2 positions and a ring with fewer than 4 are dropped (an outer ring takes its polygon); an empty result keeps its type.  A size of 0 leaves that axis alone.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_snaptogrid({type:'LineString',coordinates:[[1.1,1.1],[1.2,1.2],[2.5,2.5],[3.5,3.5]]}, 1.0), st_snaptogrid({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, 1.0)"
```
```mdtest-output
{type:"LineString",coordinates:[[1.,1.],[2.,2.],[4.,4.]]}
{type:"Polygon",coordinates:[]}
```

1.1 and 1.2 both round to 1, so the repeated position is removed; 2.5 rounds to 2 and 3.5 to 4 (half to even).
Every position of the 0.1 degree square rounds to (-71, 47), so its ring collapses and the polygon is dropped: a
grid coarser than a feature erases it.

## st_translate

```
st_translate(g geometry, dx float64, dy float64) -> geometry
```

PostGIS: `ST_Translate(geom, deltax, deltay)`.

Every position moved by (dx, dy), in the units of the coordinates: degrees for longitude and latitude, so
0.01 is about 760 m east–west and 1.1 km north–south at 46.8° N.  To move by a distance in metres, use
[st_project](st_azimuth.md) on a point, or project the geometry first ([st_transform](st_transform.md)).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_translate(st_point(-71.2, 46.8), 0.5, -0.25)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-70.7,46.55]}::Point
```

## st_scale

```
st_scale(g geometry, sx float64, sy float64) -> geometry
```

PostGIS: `ST_Scale(geom, XFactor, YFactor)`.

Every position multiplied by (sx, sy), about (0, 0).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_scale({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 2.0, 0.5)"
```
```mdtest-output
{type:"LineString",coordinates:[[-142.6,23.4],[-142.5,23.425],[-142.4,23.4]]}
```

## st_rotate

```
st_rotate(g geometry, angle float64) -> geometry
st_rotate_origin(g geometry, angle float64, x0 float64, y0 float64) -> geometry
```

PostGIS: `ST_Rotate(geom, rotRadians)`, `ST_Rotate(geom, rotRadians, x0, y0)`.

A counter-clockwise rotation by `angle` radians about (0, 0), or about (x0, y0).  Unlike
[st_azimuth and st_project](st_azimuth.md), which measure angles clockwise from north, `st_rotate` turns
counter-clockwise, as PostGIS `ST_Rotate`: to turn a geometry clockwise, pass a negative angle.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_rotate_origin(st_point(-71.2, 46.8), pi() / 2.0, -71.3, 46.8)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.30000000000001,46.89999999999999]}::Point
```

The exact answer is (-71.3, 46.9); the last digits come from floating point (cos(π/2) is 6e-17, not 0, and
-71.2 − (-71.3) is not exactly 0.1).  Round, or snap with `st_snaptogrid`, before comparing positions.

## st_affine

```
st_affine(g geometry, a, b, d, e, xoff, yoff float64) -> geometry
```

PostGIS: `ST_Affine(geom, a, b, d, e, xoff, yoff)`.

x' = a x + b y + xoff, y' = d x + e y + yoff for every position (the 2D form; an altitude is kept).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_affine(st_point(1, 2), 2.0, 0.0, 0.0, 3.0, 10.0, 20.0)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[12.,26.]}::Point
```

## st_clipbybox2d

```
st_clipbybox2d(g geometry, box {xmin, ymin, xmax, ymax} | geometry) -> geometry
```

PostGIS: `ST_ClipByBox2D(geom, box)`.

The part of `g` in the box (a record, or a geometry whose bounding box is used).  Polygons: Sutherland–Hodgman on each ring; as in PostGIS the result may be invalid (edges along the box where a concave polygon leaves and comes back) but its area is right.  Lines: the pieces inside (a `MultiLineString` when several).  Points: those in the box, edges included.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_clipbybox2d({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}, {xmin:-71.25, ymin:46.85, xmax:-71.0, ymax:47.0})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.2,46.9],[-71.25,46.9],[-71.25,46.85],[-71.2,46.85],[-71.2,46.9]]]}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_clipbybox2d({type:'LineString',coordinates:[[-71.3,46.85],[-71.1,46.85],[-71.1,46.86],[-71.3,46.86]]}, st_makeenvelope(-71.25, 46.8, -71.2, 46.9))"
```
```mdtest-output
{type:"MultiLineString",coordinates:[[[-71.25,46.85],[-71.2,46.85]],[[-71.2,46.86],[-71.25,46.86]]]}
```
