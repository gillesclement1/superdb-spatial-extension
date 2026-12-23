# Benchmarks

The times and memory measured for some functions and operators, moved here from their pages.  They are observed
figures, not guarantees: each was measured once, on a developer's machine, with the SuperDB build of its day; the
machine, its memory and the exact versions were not recorded.  Read them as orders of magnitude, and as a
comparison with the tool named in the same measure (run on the same machine), not as a prediction for other data or
hardware.  The accuracy checks stay on the pages of the functions, with the validation scripts that repeat them.

<a id="st_affine"></a>
## Affine, Grid and Clip

From [Affine, Grid and Clip](super-sql/functions/st_affine.md).

On the 1 334 municipalities of Québec ten times (3.1 million positions), `st_translate`, `st_scale`, `st_rotate` and
`st_affine` take about 2.3 s, `st_snaptogrid` 5.7 s and `st_clipbybox2d` 11 s (SpatiaLite: 0.2–2.5 s).

<a id="st_closest"></a>
## Sphere Distance and Closest Point

From [Sphere Distance and Closest Point](super-sql/functions/st_closest.md).

On 50 000 points, each against a municipal boundary of about 230 edges, `st_distancesphere` took 11.5 s
(SpatiaLite's planar `ST_Distance`: 0.4 s), `st_closestpoint` and `st_shortestline` 19 s (SpatiaLite's planar
functions: 2.2 s).

`st_distancesphere` of two points: 1 million pairs in 2 s, about 5× DuckDB's `ST_Distance_Sphere` once SuperDB's
start-up is taken off.

<a id="st_compare"></a>
## Comparing Two Geometries

From [Comparing Two Geometries](super-sql/functions/st_compare.md).

`geo-frechet.sh` on two lines of 700 and 650 positions: 15 s.

<a id="st_formats"></a>
## WKT, SVG, KML, GML, Geohash

From [WKT, SVG, KML, GML, Geohash](super-sql/functions/st_formats.md).

`st_geomfromtext`: 13 340 multipolygons of 3.1 million positions in 25 s (SpatiaLite's `GeomFromText`: 8.7 s);
1.6 GB of memory at the peak for those 13 340 (SpatiaLite: 61 MB), 249 MB for the 1 334 municipalities of Québec.

`st_assvg`: the absolute form, 13 340 multipolygons in 3.8 s (SpatiaLite: 0.9 s); the relative form
(`st_assvg_opts(g, 1, n)`), 9.2 s and 860 MB at the peak for the same layer (SpatiaLite: 0.9 s, 240 MB).

`st_geohash`: 1 million points in 5.4 s (SpatiaLite's `GeoHash`: 0.8 s).  `st_pointfromgeohash`: about 3.8 s for
1 million hashes of 7 characters.

<a id="st_lines"></a>
## Lines

From [Lines](super-sql/functions/st_lines.md).

`geo-subdivide.sh` on 20 random star-shaped polygons of 200 to 2 000 positions, with `M` = 64 (3 165 pieces): 25 s.

<a id="st_linear_referencing"></a>
## Linear Referencing

From [Linear Referencing](super-sql/functions/st_linear_referencing.md).

On 13 340 lines (the outer rings of the 1 334 municipalities of Québec, ten times), `st_lineinterpolatepoint` took
8.6 s and `st_linesubstring` 9.5 s, against 0.46 s for DuckDB to compute the geodesic lengths alone
(`ST_Length_Spheroid`) and 0.2–0.4 s for SpatiaLite's planar functions.

<a id="geo_dbscan"></a>
## geo_dbscan, geo_cluster_within

From [geo_dbscan, geo_cluster_within](super-sql/operators/geo_dbscan.md).

Memory: about 3 KB a point a round (1.2 GB for 15 000 restaurants at 300 m).

<a id="geo_geocode"></a>
## Geocoding

From [Geocoding](super-sql/operators/geo_geocode.md).

About 1.5 s for the 3,000 addresses of the test against the RQA.

<a id="statistics"></a>
## Spatial Statistics

From [Spatial Statistics](super-sql/statistiques/intro.md).  Measured on 2026-12-22 with the Rust build of SuperDB, on
the 1 334 municipalities and the 3 617 public schools of Québec.  Each measure, with its data, is in the
[benchmarks on GitHub](https://github.com/gillesclement1/superdb-spatial-extension/blob/main/BENCHMARKS.md).

| Family | Time | Compared with R |
|---|---|---|
| Weights (contiguity, nearest neighbours, distance) | 0.3 to 0.8 s; 5 s for bands of 50 km | faster than `poly2nb` (1 s) |
| Autocorrelation (Moran, LISA, Gi\*, Geary, join count, Lee) | 0.02 to 0.1 s; 0.3 to 0.8 s with 999 permutations | as fast or faster |
| Point patterns (centrography, KDE, Ripley's K, quadrat test) | 0.1 to 3.2 s | not measured |
| Interpolation (IDW, variogram, kriging, spline) | 0.14 to 4.6 s | gstat is 2 to 50 times faster, except for cross-validation (0.9 s against 20 s) |
| Geographically weighted (GWR, GWSS) | 0.15 to 0.3 s | GWmodel: 0.04 to 0.34 s |
| Emerging hot spots, 10 years | 4 s | sfdep: 1.6 min |
| Relative risk | 1 s; 13 s for the bandwidth | spatstat is 70 to 100 times faster |

The memory grows with the number of pairs of the weights, about 360 bytes a pair.  Distance bands wide enough to give
every unit thousands of neighbours are the limit.

<a id="v2"></a>
## Version 2.0 against 1.x

On a layer stored typed, 2.0 runs at the speed of 1.x, in the same memory (over 115 operations, 0.98 of its time
and 0.99 of its memory, in geometric mean, 5 rounds each); on GeoJSON layers it takes 13 % more time and 11 % more
memory, mostly in small functions.  The method, the families, the regressions that remain and their causes are in the
[benchmarks on GitHub](https://github.com/gillesclement1/superdb-spatial-extension/blob/main/BENCHMARKS.md#extension-20-against-1x).
