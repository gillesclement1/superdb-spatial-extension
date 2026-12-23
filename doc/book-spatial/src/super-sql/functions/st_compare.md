# Comparing Two Geometries

*Functions*

the Hausdorff distance, the Fréchet distance, the largest distance and the longest line between two geometries

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-compare.spq`.  The examples run in
the `lib/` directory.  Planar, in the units of the coordinates (degrees), as PostGIS on `geometry` in EPSG:4326.
They compare every vertex of one geometry with the other: O(n m) for n and m positions, for geometries of up to a
few thousand positions each.

| Function | Returns |
|---|---|
| [`st_hausdorffdistance`](#st_hausdorffdistance) | float64 |
| [`st_maxdistance`](#st_maxdistance-st_longestline) | float64 |
| [`st_longestline`](#st_maxdistance-st_longestline) | LineString |
| [`geo-frechet.sh`](#geo-frechetsh) (multi-step) | `{..., d}` |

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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-compare.spq -s -c "values st_hausdorffdistance({type:'LineString',coordinates:[[0,0],[2,0]]}, {type:'LineString',coordinates:[[0,1],[1,2],[2,1]]})"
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
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-compare.spq -s -c "values {d:st_maxdistance(st_point(-71.2, 46.8), st_makeenvelope(-71.3, 46.7, -71.25, 46.75)), l:st_longestline(st_point(-71.2, 46.8), st_makeenvelope(-71.3, 46.7, -71.25, 46.75))}"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{d:0.14142135623730148,l:{coordinates:[[-71.2,46.8],[-71.3,46.7]]}::LineString}
```

## geo-frechet.sh

*Multi-step operation*

```
sh scripts/geo-frechet.sh INPUT OUTPUT
input:   pairs {..., a: geometry, b: geometry}
output:  BSUP {..., a, b, d: float64}            (d null when a geometry is empty; an error when one is null, absent or not valid)
```

PostGIS: `ST_FrechetDistance(a, b)` (GEOS's discrete Fréchet distance, without densifying).

Two walks, one along the positions of `a` and one along those of `b`, both forward only, one step at a time on
either or both: `d` is the shortest leash that lets them go from start to end together.  Unlike the Hausdorff
distance it sees the order of the positions: a line and its reverse are at their full length apart.  Positions are
taken in order, rings and parts one after another, as GEOS does.

**Method.**  The dynamic program of Eiter and Mannila over the n × m pairs of positions.  SuperSQL has no loop:
each row is a prefix scan (a cell is the previous one clamped between two values, and clamps compose into clamps),
computed in 12 doubling passes, so rows of up to 4096 positions; the driver advances 16 rows of every pair a pass
until all are done (the geometry with fewer positions gives the rows).  Squared distances throughout, the root at
the end.  Long lines are slow (see
[Benchmarks](../../benchmarks.md#st_compare)).

Against GEOS 3.15 (`geosop frechetDistance`), on 44 pairs (39 polygons and lines, 5 walks of 40 to 700 positions):
43 identical.  On the last one GEOS gives 1.0648 and this script 1.0473; a check of every path at that leash
finds one, so 1.0473 is the minimum and GEOS's value is too large there (its implementation since 3.13 fills only
part of the matrix).

```mdtest-command dir=lib
echo '{pair:1,a:{type:"LineString",coordinates:[[0,0],[1,0],[2,0]]},b:{type:"LineString",coordinates:[[0,1],[1,2],[2,1]]}}
{pair:2,a:{type:"LineString",coordinates:[[0,0],[10,0]]},b:{type:"LineString",coordinates:[[10,0],[0,0]]}}' > ~/pairs.sup
sh ../scripts/geo-frechet.sh ~/pairs.sup ~/fr.bsup
super -s -c "values {pair, d} | sort pair" ~/fr.bsup
```
```mdtest-output
{pair:1,d:2.}
{pair:2,d:10.}
```

Pair 1 walks vertex by vertex, and the leash is set by (1 0) and (1 2), 2 apart; pair 2 is a line and its reverse,
whose Hausdorff distance is 0.  The distance is discrete, so it depends on the vertices and not only on the shape:
without the vertex (1 0), which does not change line a, pair 1 gives √5 ≈ 2.236, as GEOS does.

## See also

- [st_distance, st_dwithin](st_measures.md), the shortest distance, in metres on the ellipsoid
- [Sphere distance and closest point](st_closest.md), `st_shortestline`
- PostGIS [ST_HausdorffDistance](https://postgis.net/docs/ST_HausdorffDistance.html),
  [ST_FrechetDistance](https://postgis.net/docs/ST_FrechetDistance.html),
  [ST_MaxDistance](https://postgis.net/docs/ST_MaxDistance.html), [ST_LongestLine](https://postgis.net/docs/ST_LongestLine.html)
