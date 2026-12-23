# Benchmarks of the spatial statistics

The details behind the summary of the [Benchmarks](https://gillesclement1.github.io/superdb-spatial-extension/benchmarks.html#statistics) page of the book: each
measure, its data and the tool it is compared with.  They are observed figures, not guarantees: measured once, on a
laptop.

Measured on 2026-12-22 with the Rust build of SuperDB, for the operators of [Spatial Statistics](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/statistiques/intro.html).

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

