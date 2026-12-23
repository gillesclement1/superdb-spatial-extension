# Median, Square Grid, Random Points

*Functions and an operator*

The geometric median of points, a square grid over a geometry, random points in a polygon: three functions of
PostGIS

Library: `geo-points.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-knn.spq`, `st.spq`, `st-extra.spq` and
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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values st_geometricmedian({type:'MultiPoint',coordinates:[[10,10],[10,40],[40,10],[190,190]]}, null, 1000, false)"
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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values {name:'trait', geometry:{type:'LineString',coordinates:[[-71.25,46.81],[-71.21,46.83]]}} | geo_square_grid 0.02 | values {name, i, j, cell}"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
{name:"trait",i:-3563,j:2340,cell:{coordinates:[[[-71.26,46.800000000000004],[-71.26,46.82],[-71.24,46.82],[-71.24,46.800000000000004],[-71.26,46.800000000000004]]]}::Polygon}
{name:"trait",i:-3563,j:2341,cell:{coordinates:[[[-71.26,46.82],[-71.26,46.84],[-71.24,46.84],[-71.24,46.82],[-71.26,46.82]]]}::Polygon}
{name:"trait",i:-3562,j:2340,cell:{coordinates:[[[-71.24,46.800000000000004],[-71.24,46.82],[-71.22,46.82],[-71.22,46.800000000000004],[-71.24,46.800000000000004]]]}::Polygon}
{name:"trait",i:-3562,j:2341,cell:{coordinates:[[[-71.24,46.82],[-71.24,46.84],[-71.22,46.84],[-71.22,46.82],[-71.24,46.82]]]}::Polygon}
{name:"trait",i:-3561,j:2340,cell:{coordinates:[[[-71.22,46.800000000000004],[-71.22,46.82],[-71.2,46.82],[-71.2,46.800000000000004],[-71.22,46.800000000000004]]]}::Polygon}
{name:"trait",i:-3561,j:2341,cell:{coordinates:[[[-71.22,46.82],[-71.22,46.84],[-71.2,46.84],[-71.2,46.82],[-71.22,46.82]]]}::Polygon}
```

The corners are `i × size` and `j × size` as computed in floating point, as in PostGIS: 2340 × 0.02 is
46.800000000000004.

## st_generatepoints

```
st_generatepoints(g Polygon | MultiPolygon, npoints int64, seed int64) -> MultiPoint
```

PostGIS: `ST_GeneratePoints(g, npoints, seed)`.

`npoints` points drawn at random, uniformly in the plane of the coordinates, inside the polygon or on its boundary
(holes excluded).  Uniform in the coordinates: in degrees, a square degree near the pole is smaller on the ground
than at the equator, so points in longitude and latitude are denser on the ground toward the pole; project the
polygon first ([st_transform](st_transform.md)) for points uniform in area, then project the points back.

Each candidate `k` takes three draws: draw `3k` chooses a polygon of a MultiPolygon with a probability
proportional to its area, draws `3k + 1` and `3k + 2` give x and y in the bounding box of that polygon, and the
candidate is kept when it falls inside that polygon; the first `npoints` kept, in the order of `k`.  Candidates go
by batches sized from the share of the boxes the polygons fill; a polygon that fills so little of its box (a
sliver along a diagonal) that more than 524,288 candidates would be needed gives an error at once, rather than
minutes of work: ask fewer points, or split it.

The same seed (an integer, 1 or more) gives the same points, on every engine; there is no seed-less form.  The
generator is not PostGIS's, so the points differ from PostGIS's for the same seed, and it is not SuperDB's
`random()` either, so that the points of a seed stay the same whatever becomes of that function: it is L'Ecuyer's
combined generator (1988), `s1 ← 40014 s1 mod 2147483563`, `s2 ← 40692 s2 mod 2147483399`, `u = ((s1 - s2) mod
2147483562) / 2147483563` (0 counts as 2147483562).  Each seed has its own stream, split off by jumping ahead as in
L'Ecuyer and Côté's package (1991): from `s1 = s2 = 12345`, the stream of a seed starts `seed × 2^40` steps
further, so neighbouring seeds give unrelated points and the streams of seeds 1 to 2,097,152 do not overlap
within 2^40 draws.  Draw `k` of a stream is computed directly (`40014^(k + 1) mod m` by squaring), not by running
the sequence.  It is good enough for sampling and for tests; it is not a cryptographic generator.  `npoints` 0
gives an empty MultiPoint; a seed or `npoints` that is not an integer, a seed below 1, a geometry other than a
polygon, or a polygon without area, an error.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I st.spq -I st-extra.spq -I geo-stats.spq -I geo-points.spq -s -c "values st_generatepoints({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}, 3, 42)"
```
```mdtest-output
{type:"MultiPoint",coordinates:[[-71.22457817354666,46.85140042820434],[-71.23694294436842,46.80277741171237],[-71.22501453972713,46.85360995454567]]}
```
