# Median, Square Grid, Random Points

*Functions and an operator*

The geometric median of points, a square grid over a geometry, random points in a polygon: three functions of
PostGIS

Library: `geo-points.spq` (with `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq` and
`geo-stats.spq`).  The examples run in the `lib/` directory.  All are planar, on the coordinates as they are (in
degrees for longitude and latitude), as PostGIS on `geometry`: project first with
[st_transform](st_transform.md) for a median in metres.

| Name | Kind | Returns | PostGIS |
|---|---|---|---|
| [`st_geometricmedian`](#st_geometricmedian-geo_geometric_median) | function | Point | `ST_GeometricMedian` |
| [`geo_geometric_median`](#st_geometricmedian-geo_geometric_median) | function | Point | `ST_GeometricMedian` with M weights |
| [`geo_square_grid`](#geo_square_grid) | operator | `{...row, i, j, cell: Polygon}` | `ST_SquareGrid` |
| [`st_generatepoints`](#st_generatepoints) | function | MultiPoint | `ST_GeneratePoints` with a seed |

## st_geometricmedian, geo_geometric_median

```
st_geometricmedian(g MultiPoint, tolerance float64, max_iter int64, fail_if_not_converged bool) -> Point
geo_geometric_median(g MultiPoint, weights [float64], tolerance float64, max_iter int64, fail bool) -> Point
```

PostGIS: `ST_GeometricMedian(geom, tolerance, max_iter, fail_if_not_converged)`; the weights are the M values in
PostGIS, a separate array here (GeoJSON has no M).  R: `Gmedian::Weiszfeld` (same algorithm).

The point that minimises the sum of the distances to the points (weighted): unlike the mean, one far point does not
drag it.  PostGIS's algorithm step for step (`liblwgeom/lwgeom_median.c`): start at the weighted mean, then
Weiszfeld's steps, with Vardi and Zhang's correction when the current point is one of the points; stop when the
weighted sum of distances goes down by less than `tolerance`, or after `max_iter` steps.  A null tolerance is
PostGIS's default, 1e-6 × the smaller side of the bounding box (at least 1e-8).  When `max_iter` steps did not
converge, `fail` true gives an error, false the last point.  `max_iter` is at most 1,000 here (each step is a
recursive call; PostGIS's default is 10,000).  Points of weight 0 are left out, a negative weight is an error; a
Point gives itself, an empty MultiPoint an empty Point.  In 2D only (PostGIS also does 3D).

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values st_geometricmedian({type:'MultiPoint',coordinates:[[10,10],[10,40],[40,10],[190,190]]}, null, 1000, false)"
```
```mdtest-output
{type:"Point",coordinates:[25.01778421249728,25.01778421249728]}
```

PostGIS's documentation gives `POINT(25.01778421249728 25.01778421249728)` for this example; the mean is (62.5,
62.5).

## geo_square_grid

```
geo_square_grid <size>
input:   {geometry: any geometry, ...}
output:  {...row, i: int64, j: int64, cell: Polygon}     (one row per square)
```

PostGIS: `ST_SquareGrid(size, bounds)`.

The squares of side `<size>` (in the units of the coordinates) of the grid whose origin is (0, 0), that cover the
bounding box of each row's geometry: columns `floor(xmin / size)` to `floor(xmax / size)`, rows likewise, as
PostGIS; the square `(i, j)` goes from `(i size, j size)` to `((i + 1) size, (j + 1) size)`, outlined clockwise from
its lower left corner as PostGIS writes it.  The squares cover the box, not the geometry: keep those that meet it
with a test of your own.  Sorted by `i`, `j`.  `<size>` 0 or less, or an empty geometry, gives no row; more than
1,048,576 squares, an error.  PostGIS reads the box in single precision, rounded outwards: a bound that lies on a
grid line within that rounding can give PostGIS one more column or row.

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {name:'trait', geometry:{type:'LineString',coordinates:[[-71.25,46.81],[-71.21,46.83]]}} | geo_square_grid 0.02 | values {name, i, j, cell}"
```
```mdtest-output
{name:"trait",i:-3563,j:2340,cell:{type:"Polygon",coordinates:[[[-71.26,46.800000000000004],[-71.26,46.82],[-71.24,46.82],[-71.24,46.800000000000004],[-71.26,46.800000000000004]]]}}
{name:"trait",i:-3563,j:2341,cell:{type:"Polygon",coordinates:[[[-71.26,46.82],[-71.26,46.84],[-71.24,46.84],[-71.24,46.82],[-71.26,46.82]]]}}
{name:"trait",i:-3562,j:2340,cell:{type:"Polygon",coordinates:[[[-71.24,46.800000000000004],[-71.24,46.82],[-71.22,46.82],[-71.22,46.800000000000004],[-71.24,46.800000000000004]]]}}
{name:"trait",i:-3562,j:2341,cell:{type:"Polygon",coordinates:[[[-71.24,46.82],[-71.24,46.84],[-71.22,46.84],[-71.22,46.82],[-71.24,46.82]]]}}
{name:"trait",i:-3561,j:2340,cell:{type:"Polygon",coordinates:[[[-71.22,46.800000000000004],[-71.22,46.82],[-71.2,46.82],[-71.2,46.800000000000004],[-71.22,46.800000000000004]]]}}
{name:"trait",i:-3561,j:2341,cell:{type:"Polygon",coordinates:[[[-71.22,46.82],[-71.22,46.84],[-71.2,46.84],[-71.2,46.82],[-71.22,46.82]]]}}
```

The corners are `i × size` and `j × size` as computed in floating point, as in PostGIS: 2340 × 0.02 is
46.800000000000004.

## st_generatepoints

```
st_generatepoints(g Polygon | MultiPolygon, npoints int64, seed int64) -> MultiPoint
```

PostGIS: `ST_GeneratePoints(g, npoints, seed)`.

`npoints` points drawn at random, uniformly in the plane of the coordinates, inside the polygon or on its boundary
(holes excluded).  The same seed (1 or more) gives the same points; there is no seed-less form, SuperDB having no
random source.  The generator is not PostGIS's, so the points differ from PostGIS's for the same seed: it is
L'Ecuyer's combined generator (1988), `s1 ← 40014 s1 mod 2147483563`, `s2 ← 40692 s2 mod 2147483399`, `u = ((s1 -
s2) mod 2147483562) / 2147483563`, started from `s1 = 1 + seed mod 2147483562`, `s2 = 1 + seed mod 2147483398`, the
first 16 draws skipped, draw `2k` giving x and `2k + 1` y of candidate `k` in the bounding box; candidates outside
are dropped, in batches, until `npoints` are kept.  Draw `k` is computed directly (`40014^k mod m` by squaring),
not by running the sequence.  It is good enough for sampling and for tests; it is not a cryptographic generator.
`npoints` 0 gives an empty MultiPoint; seed below 1, a geometry other than a polygon, or a polygon without area,
an error.

```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values st_generatepoints({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}, 3, 42)"
```
```mdtest-output
{type:"MultiPoint",coordinates:[[-71.20521405746378,46.88006832837397],[-71.2029300404941,46.81625759763731],[-71.21777883037515,46.835727744287276]]}
```
