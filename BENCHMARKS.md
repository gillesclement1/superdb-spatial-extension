# Benchmarks

The details behind the summaries of the [Benchmarks](https://gillesclement1.github.io/superdb-spatial-extension/benchmarks.html) page of the book: the
[spatial statistics](#spatial-statistics), each measure with its data and the tool it is compared with, and
[version 2.0 against 1.x](#extension-20-against-1x).  They are observed figures, not guarantees, measured on a laptop.

## Spatial statistics

Measured once, on 2026-12-22, with the Rust build of SuperDB, for the operators of [Spatial Statistics](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/statistiques/intro.html).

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

## Extension 2.0 against 1.x

**Method.**  Measured on 2026-12-23 with the Rust build of SuperDB (`4d8853b`), on synthetic layers and on the
municipalities of Québec repeated ten times (13,340 multipolygons): 1.x on a GeoJSON layer, 2.0 on the same GeoJSON
layer, and 2.0 on the same layer stored typed (written to BSUP once, outside the timing).  Each of the 115
operations runs 5 rounds, the three columns one after the other in an order that turns; the figures are the medians,
real time and the largest resident memory of a `super` process.  Below 0.2 s a gap of 10 to 20 % can be one step of
the clock.  Every output is read back, written as GeoJSON, sorted and compared with 1.x byte for byte.

**Synthesis**, 2.0 against 1.x, geometric mean of the ratios over the 115 operations:

| | Time | Median | Slower by more than 5 % | Faster by more than 5 % | Memory |
|---|---|---|---|---|---|
| 2.0, layer stored typed | 0.98 | 1.01 | 19 | 14 | 0.99 |
| 2.0, GeoJSON layer | 1.13 | 1.03 | 47 | 6 | 1.11 |

On the 71 operations of 1 s or more: 1.02 typed, 1.04 on GeoJSON.

**By family** (time, typed then GeoJSON): measures 0.97 and 1.27; predicates 1.02 and 1.19; constructors and
accessors 1.06 and 1.59; formats 0.99 to 1.02 and 1.01; transformations 0.96 and 1.05; relations and DE-9IM 0.92 and
1.00; areas of intersection 1.13 and 1.15; preparation and validation 0.98 and 1.00; build and overlay drivers 1.10
and 1.12; simplification 1.00 and 1.02; knn and DBSCAN 1.01 and 1.01; spatial statistics 0.78 and 0.97.  Gains:
`st_geohash` −20 % (the box computed once), `st_expand` −38 to −47 %, `st_generatepoints` −18 %,
`geo_weights_contig` −29 to −53 %, `geo_square_grid` −91 % on a typed layer (and −96 % of memory).

**Regressions that remain**, on a typed layer:
- `geo_area` +48 %, `geo_intersection_area`, `geo_area_shares` and `geo_length_in` +29 to +33 % (memory +18 to
  +26 %), in both forms: their pieces are collected, sorted and summed pairwise, so that every run gives the same
  bytes.  Wanted.
- The drivers of `scripts/`: `geo-overlay.sh` +16 to +22 %, `geo-subdivide.sh` +19 %, `geo-makevalid.sh` +15 %,
  `geo-buffer.sh` +11 %, `geo-build.sh` and `geo-concavehull.sh` +2 %: `geo_check` adds two or three queries (reading
  and typing the input, good rows and error rows) and each process compiles `geo-types.spq`.
- `st_extent` +21 % and `st_collect_array` +18 % (memory +30 to +70 %): each member is checked and typed.
- Small functions (`st_geometrytype`, `st_isclosed`, `st_makeline`, `st_transform` of points) +10 to +20 %, often
  one step of the clock: the fixed cost of the typed form.

On a GeoJSON layer, 2.0 checks and types each argument (`_gt_in`, which reads every position) and writes the result
back as GeoJSON (`_gt_out`): a few % on heavy computations, ×2 to ×7 on functions that compute almost nothing
(`st_x` and `st_y` ×7, `st_pointn` and `st_makeline` ×3, `st_npoints` and `st_distancesphere` +75 %).  The
predicates point in polygon still take about 150 MB where 1.x takes 50 MB: the engine evaluates the arguments of a
function for the whole batch, so the typed rings of each polygon stay in memory; a subquery per row would fix the
memory at the cost of 50 % more time.

**Three fixes before the release**, 2.0 (GeoJSON, then typed) before and after, against 1.x:

| | 1.x | GeoJSON before → after | Typed before → after |
|---|---|---|---|
| `st_collect` of two points, 1 million pairs | 0.13 s | 5.12 → 0.30 s | 5.01 → 0.12 s |
| `st_geometryn` (with `st_exteriorring`, `st_numinteriorrings`), 13,340 multipolygons | 0.12 s, 241 MB | 0.34 → 0.22 s, 403 → 276 MB | 0.24 → 0.13 s, 347 → 247 MB |
| Point in polygon (`st_intersects`, `st_contains`, `st_within`, `st_covers`, `st_disjoint`), 50,000 pairs, memory | about 50 MB | 223 to 255 → 143 to 157 MB | 233 to 235 → 49 to 51 MB |

`st_collect` of two geometries compares their two types, as 1.x did, instead of going through the path of an
array; `st_geometryn` builds the one part it takes instead of all of them, twice; the predicates compute the rings
of the polygon inside the subquery of each row.  The times of the predicates do not change (1.98 s in 1.x, 2.21 s
on GeoJSON, 2.00 s typed).  The outputs are the same bytes before and after, and the same as 1.x.

**Expected differences of results.**  The sums of areas and lengths come out with other last digits than 1.x,
because the sum is now sorted and pairwise (1.x depended on the order of the rows): `geo_area` 12,460 values of
13,340, at most 1.4e-11 relative; `geo_intersection_area` and `geo_area_shares` 3,577 pairs of 3,883, at most
2.0e-8 relative (0.01 m²); `geo_length_in` 9,147 of 34,508, at most 2.0e-15.  A layer with a row without a
geometry: 1.x fails in `geo-buffer.sh`, `geo-subdivide.sh` and `geo-concavehull.sh`, gives nothing from
`geo-overlay.sh` and drops the row from `geo-makevalid.sh`; 2.0 gives the other rows as from the complete layer, and
the row with its error.  Everything else gives the same GeoJSON and the same numbers, byte for byte, in the three
columns.
