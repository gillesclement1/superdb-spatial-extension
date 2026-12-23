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

From [Spatial Statistics](super-sql/statistiques/intro.md), measured on 2026-12-22 with the Rust build of SuperDB,
on a laptop.

On the 1 334 municipalities of Québec: queen or rook weights (`geo_weights_contig`, 7 474 pairs) 0.3 s and 250 MB;
`geo_moran`, `geo_lisa`, `geo_gi_star` and `geo_eb_rate` 0.1 s each (R's `poly2nb` alone: 1 s).  With 999
permutations: `geo_moran_mc` 0.3 s (9 999: 2 s; R's `moran.mc`: 1.3 s), `geo_lisa_perm` 0.8 s and 100 MB (9 999:
7 s and 490 MB; R's `localmoran_perm`, in C: 2.6 s).  `geo_geary`, `geo_joincount` and `geo_lee` 0.02 s each (R's
`lee.test`, which builds the full matrix: 0.18 s).  `geo_variogram` on the 1,281 municipalities, cutoff 300 km:
0.14 s (gstat 0.015 s); `geo_idw` from them to 3,617 schools over the 4.6 million pairs of a cross join, 12
nearest: 2.0 s and 1.2 GB (gstat 0.09 s).  `geo_gwr` on 1,051 municipalities, bisquare of 100 km: 0.3 s and
220 MB (GWmodel 0.04 s); `geo_gwss` 0.15 s (GWmodel 0.34 s).  `geo_emerging_hotspots` on 1,281 municipalities over 10 years, 199
permutations: 4 s and 75 MB (sfdep 1.6 min).  Kriging (`geo_krige_points`) from the 1,334 municipal centroids to
1,600 targets, 16 nearest within 100 km: 0.3 s and 63 MB (gstat 0.12 s); 64 nearest within 200 km: 2.4 s
(gstat 0.05 s).  Leave-one-out cross-validation, 16 nearest: `geo_krige_cv` 0.9 s, `geo_idw_cv` 0.2 s (gstat's
`krige.cv` 20 s).  `geo_relrisk` at the 1,334 points, sigma 20 km: 1.0 s and 300 MB (spatstat 0.01 s);
`geo_relrisk_bw` 13 s (spatstat 0.18 s).  The thin plate spline (`geo_tps_points`) of 500 of the centroids at
1,600 targets: 4.6 s and 560 MB.

On the 3 617 public schools: 8 nearest neighbours (`geo_weights_knn`) 0.5 s, 220 MB; neighbours within 5 km
(`geo_weights_dist`, 111 000 pairs) 0.8 s; within 50 km (2.2 million pairs) 5 s and 0.8 GB, then `geo_moran` 3.5 s
and `geo_lisa` 0.4 s on them.  Centre, ellipse, bandwidth and Clark-Evans: 0.1 s or less.  `geo_kde` at the 25 326
centres of a 0.02° grid over southern Québec, h = 10 km: 3.2 s.  `st_geometricmedian` of the 3 617 schools: 0.1 s;
`st_generatepoints` of 10 000 points in a triangle: 0.7 s.  Ripley's K (`geo_kest`) of the 3 617 schools in a
rectangle, r up to 20 km in 100 steps, four corrections: 0.4 s and 270 MB; of the 484 schools of Montréal in its
polygon, up to 3 km: 0.15 s.  Quadrat test (`geo_quadrat_test`): the schools of Montréal, 10 × 10 quadrats clipped to
the polygon, 0.2 s; the schools of Québec in a rectangle, 50 × 50, 0.1 s.

The memory grows with the number of pairs of the weights, about 360 bytes a pair when building them: distance bands
wide enough to give every unit thousands of neighbours are the limit.

