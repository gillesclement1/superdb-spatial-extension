# Changelog

The details of each version of the extension: what changed, how it was measured and checked, and the limits.
The [Changes](https://gillesclement1.github.io/superdb-spatial-extension/changes.html) page of the book gives the summary.

## Version 3.0.0 (prototype), 2026-12-29: two SuperSQL packages, `spatial` and `postgis`

A prototype on the branch `package`, for SuperDB with packages and imports
([superdb/super#7807](https://github.com/superdb/super/pull/7807), not merged yet); `main` stays on 2.x.

- **The library is a package.**  `package.sup` at the root lists the 37 scripts of `lib/`; `super get` installs it
  and `import spatial` loads it, in place of a list of `-I` files.  All its scripts form one scope.
- **Short names.**  The prefixes `st_`, `geo_`, `geo9_` and `GEO_` are gone: `st_area` is `spatial.area`, `geo_knn`
  is `spatial.knn`, `GEO_SEQ` is `spatial.SEQ`.  330 public names, 24 exceptions where the short name was taken or
  would hide a built-in function or a field: `geo_area` (operator) is `spatial.areas` (functions and operators share
  one namespace); `st_split`, `st_collect`, `st_collect_array`, `st_reverse` and `geo_kind` are `spatial.split_geom`,
  `spatial.collect_geom`, `spatial.collect_geom_array`, `spatial.reverse_geom` and `spatial.kindof`; the DE-9IM
  predicates `geo9_*` are `spatial.im_*`, the DE-9IM operators `spatial.de9im_*`; `GEO_A`, `GEO_B`, `GEO_F` are
  `spatial.WGS84_A`, `spatial.WGS84_B`, `spatial.WGS84_F`; `GEO_SCALE` is `spatial.COORD_SCALE`.  The full table is
  in the book ("The Two Packages").  Private names (`_…`) do not change.
- **Types named by the package.**  A typed geometry is a `spatial.Point`, …; the library reads the kind without the
  prefix for GeoJSON, WKT and WKB.  Typed layers stored by 2.x (types without a prefix) are not recognized.
- **Tables.**  `geo_contacts` and `geo9_contacts` are now `contacts` and `de9im_contacts`; the other tables keep
  their names.
- **The `postgis` package** (`postgis/`): the 114 `st_*` names of 2.x, one line each over `spatial`
  (`fn st_area(a0): ( spatial.area(a0) )`), generated from the renaming table.  No measurable cost on the Rust
  engine.
- **Checks.**  The validations `errors`, `determinism`, `knn`, `bbox`, `types` and `fixes` pass through `import` on
  the Rust engine, with an emulator of `import` (the Rust engine has none yet; in `fixes`, 6 of 144 cases differ only
  by where a message is cut at 40 characters); `buffer`, `concave`, `overlay`,
  `geostat` and `join` are not adapted yet.  The examples of the book run the same way.
- **Limits.**  The Go engine of the pull request stops on the named geometry types and lacks the functions of the
  experimental Rust engine that the library needs: through `import`, only the package mechanics and a few functions
  run there today.  `super get` copies the whole repository (about 19 MB).  The figures of the book still show the
  names of 2.x.

## Version 2.0.0, 2026-12-23: named types for the kinds of geometry

The kinds of geometry have their own named types, in a new file, `geo-types.spq`, which almost every file now needs:
add `-I geo-types.spq` to a command that lists its files (see [Migrating to 2.0](https://gillesclement1.github.io/superdb-spatial-extension/migration-2.0.html)).  Every function
and operator takes a geometry in either form, GeoJSON or typed, and a geometry computed from an argument has the
form of that argument: a query on GeoJSON layers gives the same JSON as before.  The drivers of `scripts/` give the
form of their input: GeoJSON in, GeoJSON out, typed in, typed out, never a mix.  `geo_typed` and `geo_untyped` (and
their Feature and FeatureCollection forms) go from one form to the other and back, foreign members included;
`geo_typed_as` types a column read back from Parquet or Arrow; `geo_kind`, `geo_coords`, `geo_parts` and
`geo_foreign` read a geometry in either form (see [Queries on Typed Geometries](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/typed-geometries.html)).
A layer stored typed takes half the memory for polygons.

**Performance.**  On a layer stored typed, 2.0 runs at the speed of 1.x, in the same memory (over 115 operations, 0.98 of its time
and 0.99 of its memory, in geometric mean); on GeoJSON layers it takes 13 % more time and 11 % more memory, mostly in
small functions, where checking and typing each argument costs more than the computation (see [2.0 against 1.x](BENCHMARKS.md#extension-20-against-1x)).

**One rule for the drivers: never a row lost without a signal.**  A geometry that is null or absent, not valid, or of
a kind the driver does not handle gives its row with the error (`{fid, geometry: the error}`, `{a, …}` or `{b, …}`
for the overlay, `{g, …}` for `geo-build.sh -polygons`), where 1.x left it out: `geo-makevalid.sh` and
`geo-overlay.sh` take Polygon and MultiPolygon, `geo-build.sh -polygons` non-empty Polygon and MultiPolygon,
`geo-buffer.sh` and `geo-concavehull.sh` any kind but GeometryCollection (`geo-concavehull.sh` non-empty),
`geo-subdivide.sh` any kind; `geo-frechet.sh` gives `d` as an error for a null geometry (1.x: an error in cascade,
"sqrt: error value encountered"; an empty one stays null).  `geo-overlay.sh` with a side left without a polygon gives
the result of the other side alone (nothing for an intersection, A for a difference), then the error rows, by side
and fid in both forms, with exit 0 (1.x: exit 1, "empty transaction").  `geo_check`, in `scripts/geo-lib.sh`, holds
the rule.

**Stricter on input.**  A value that is not a valid geometry gives the error of `geo_typed`, `{message, on}`, in
every function, where 1.x computed something or failed further on: coordinates of the wrong depth, strings, booleans,
nulls, or a position of fewer than 2 numbers (`[]` or `[x]` in a line or a ring, where 1.x gave a length of 0 or a
wrong extent; `[]` stays the empty Point).  A malformed bbox (not an array of numbers) makes the geometry refused, more strictly than PostGIS, which
ignores it; a `null` bbox is read as none, on a geometry, a Feature or a FeatureCollection alike.  A member `coordinates` in a GeometryCollection, or `geometries` in another
kind, is refused (RFC 7946, section 7.1) instead of being dropped; a `null` one is read as none (Parquet writes the
members a row lacks as null).

**Other changes.**  In SUP output, a geometry computed from a GeoJSON argument has float64 coordinates (`[0.,0.]`
where 1.x printed `[0,0]`).  The writers give null for null, as PostGIS.  `st_node` and `st_split` refuse a geometry
that is not linear; `st_makeline` takes two points; `st_geometryn` out of range gives null, and an error for an `n` that is not an integer (1.x: a
Polygon whose coordinates are an error); `st_collect` with a null gives the error of the other argument if it is not
valid (1.x: the value as is); an empty geometry has its
WKB, and an empty polygon contains, intersects and is within nothing (false); `st_asewkt` writes a nested
GeometryCollection.

**Constructors return the typed form.**  The constructors and readers (`st_point`, `st_makepoint`, `st_makeenvelope`,
`st_geomfromtext`, `st_geomfromwkb`, `st_geomfromgeojson`, `geo_fromflatgeobuf`, `geo_from_geoarrow`, …) and the
operators that build geometries from numbers (`geo_hex_bin`, `geo_square_grid`, …) return the typed form, with the
same coordinates; GeoJSON for the outside goes through `geo_untyped` or `st_asgeojson` (see
[What the constructors return](https://gillesclement1.github.io/superdb-spatial-extension/migration-2.0.html#what-the-constructors-return)).  `geoarrow.spq` now needs
`geo-types.spq`.

**Areas give the same bytes on every run.**  `geo_intersection_area`, `geo_area_shares`, `geo_length_in` and
`geo_area` sum their pieces sorted, then pairwise: before, the order of the rows after a join could change the last
digits from one run to the next (about 1e-12 relative).  Their rows come in the order of `a, b`.

**Spatial statistics, lot 3.**  Its operators take `lon` and `lat` and give numbers, so they are unchanged in 2.0;
like the rest, they need `-I geo-types.spq` (through `geo-points.spq`).  The window of `geo_relrisk_bw` takes a
Polygon or MultiPolygon in either form.

**How it was checked.**  `validation/types/validate.sh` compares the functions that existed before 2.0 with the
base, floats to 1e-9 relative, except for the changes listed above; `validation/types/drivers.sh` runs the
drivers and operators on four forms of each layer (GeoJSON, fused, typed, typed fused) and compares them with
1.x; `validation/determinism/area.sh` runs the areas 10 times on synthetic grids and requires the same bytes.  The
comparisons with R are unchanged (kriging 3.7e-11, thin plate spline 1.1e-10, gwss 6.6e-12, Moran 1.1e-13).

## Spatial statistics, lot 3, and two fixes

One version, three parts reviewed one by one: the third lot of spatial statistics (kriging, relative risk, the thin
plate spline), the operators that read tables of the database (now under `super db` only, on its branch `main`:
they gave wrong results under `super -c` when files of the tables' names existed), and geo_intersection_area on
invalid polygons (a wrong area is now an error).  Each part says which results change.

### Spatial statistics, lot 3

New operators, each checked against R: [geo_krige_points, geo_krige_cv and
geo_idw_cv](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_krige.html) (gstat's krige and krige.cv), [geo_relrisk and
geo_relrisk_bw](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_relrisk.html) (spatstat's relrisk and bw.relrisk),
[geo_tps_points](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_tps.html) (fields' Tps).  `validation/geostat/validate3.sh` compares 20,761
numbers with R's: the largest relative gap is 4e-11 for kriging and its cross-validation, 6e-11 for the relative
risk, 2e-10 for the thin plate spline (2.2e-9 for one badly conditioned case, below).  The first two come from
the projection, not from the computation: the extension's projections differ from PROJ's by nanometres (UTM:
0.12 mm), and with the same coordinates the gaps fall to 5e-15 (kriging) and 6e-14 (relative risk).  The spline's
come from the conditioning of its system: they fall as LAMBDA grows (2e-13 at 10,000,000 on the 400 test points),
and stay within 2e-11 on meuse.  The residuals and zscores of the cross-validations, small
differences of two values, are compared relative to the observed value.  `validation/geostat/determinism.sh` runs
the six operators 20 times on 900 points (geo_relrisk_bw with both methods): the same bytes on every run.

**Kriging: ordinary, by point, from a model of geo_variogram_fit.**  The model is the record that
[geo_variogram_fit](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_variogram.html) gives (spherical, exponential or Gaussian), so that the
variogram, its fit and the kriging follow each other in one database.  The points and targets are given in lon/lat
and projected to an EPSG in metres, as geo_idw_points; with a MAXDIST, a target meets only the points of the 9
cells around it.  Universal kriging (a trend), block kriging and cokriging are left out.  The system of each target
is solved by a Cholesky elimination, with gstat's formulas for the mean, the prediction and the variance.

**A target alone, in blocks, at most 300 points.**  A SuperSQL function applied to a batch of rows runs on all of
them together, and a recursion keeps its arguments until it returns: solved that way, 100 targets of 300 points
took 5.7 GB.  The system of a target is now solved alone (in a subquery) and in blocks of 16 steps: 233 MB for the
same 100 targets, whatever their number.  A target with more than 300 points is refused (one error, no
prediction), and so are more than 20,000,000 pairs to examine.  The time grows as n³: at 300 points, 0.5 to 0.9 s
a target (51 s for 100 targets, gstat 0.15 s), 0.14 s at 150, 0.03 s at 75.  It is the arithmetic of the
elimination, evaluated one number at a time, and not the subqueries: their fixed cost is that of the 75 points.

**Singular systems and variances 0 are errors.**  Two points at the same place among the neighbours of a target
make its system singular, nugget or not (gstat takes their covariance as the full sill): that target is an error
(gstat: NA and a warning), and so is a Gaussian model without nugget on points too close.  A variance below 1e-12
of the sill is rounding (a target at a data point) and is set to 0; in the cross-validation, a point whose twin
gives it a variance 0 has no zscore, and is an error.

**Cross-validation: leave-one-out.**  Each point is predicted from all the others (krige.cv's default nfold);
geo_idw_cv gives the prediction of geo_idw on the same pairs.

**Relative risk: the Gaussian kernel, at the points and at targets.**  At a point, from the others (relrisk at the
points); at a target, from all the points (spatstat's densityfun of each type).  The cutoffs are spatstat's (8
sigma; at the points at least twice the largest nearest-neighbour distance, 1.1 times for least squares).  The
uniform edge correction divides both densities by the same mass: it cancels in p and rr, so geo_relrisk needs no
window.  The standard errors (`se = TRUE`), the pixel images and the weighted least squares of bw.relrisk are left
out.  The sums are scaled by the weight of the nearest point, so that they never underflow: spatstat, below 8
machine epsilons (a threshold that depends on the unit of the coordinates), gives p the type of the nearest point;
here p is computed.  A place where the controls weigh nothing (an infinite rr) or a target with no point within 8
sigma is an error, never an infinite number.  All the pairs are formed: more than 20,000,000 is refused.

**geo_relrisk_bw: the sums of its method only.**  The pairs and their distances are formed once (0.5 s on the
1,334 municipal centroids); the time went to the weights and the sums of each point at each of the 32 bandwidths,
which computed the sums of both methods, over all the points.  Each method now computes its own sums, and the
weights only within its cutoffs: 25 s became 12.6 s (likelihood) and 13.2 s (least squares), for the same
numbers.  The likelihood gives the same bytes; least squares one cv in 32 that moves by its last bit (the mean of
the squares is summed in the order of its values, which no longer depends on the likelihood's).

**The thin plate spline.**  geo_tps_points is fields' Tps, with
fields' kernel and `scale.type = "unscaled"` (coordinates in metres, as every other operator), so that its LAMBDA
is fields' lambda.  The constraint on the coefficients is solved by three anchors and their barycentric
coordinates, which keeps the system positive definite for a Cholesky elimination (the same, by blocks, as
kriging's).  The spline is global, as Tps: at most 500 points (4.6 s and 560 MB).  LAMBDA is a parameter: Tps's
choice by generalised cross-validation (an optimiser) is left out.  With LAMBDA 0, which Tps refuses, the
reference solves the same equations in R; on the 400 test points that system is badly conditioned (points 42 m
apart in 85 km, condition 1e7): R passes through its points within 2e-9, the extension within 8e-10, and they are
compared within 1e-8 there, reported apart.

**The review of lot 3: no NaN, whatever the scale.**  Before publication, a review found numbers that gave NaN
without an error, and a wrong kriging without an error; each case is now an edge case of
`validation/geostat/edge3.sh`, with a check that none of their outputs holds a NaN or an infinite number.  They are
fixed by working at the scale of the data rather than by bounds:
- IDW (geo_idw, geo_idw_points, geo_idw_cv): with P 110 on points 1 km apart, every d^-P underflowed to 0, and
  the prediction was 0 / 0.  The weights are now relative to the nearest point, (d_min / d)^P: at most 1, and 1
  for the nearest, so that their sum is at least 1 (the same predictions, to rounding).
- The relative risk: with a sigma of 1e-200 metres, 2 sigma² was 0.  The weights are computed as
  exp(-((d - d_min) / sigma) ((d + d_min) / sigma) / 2): p is the type of the nearest point.
- Kriging: with a sill below about 1e-155, the products of the elimination underflowed (with a psill of 1e-200, a
  prediction of 5.41 instead of 1.577, and a variance 0), and a sill of 1e-310 gave NaN.  The model is divided by
  its sill before the systems are built, and the variance multiplied back: the prediction does not depend on that
  scale.  The zscores of geo_krige_cv come from the variance in units of the sill; one beyond the largest number
  (a sill near 1e-308) is an error.
- The thin plate spline: with LAMBDA 1e200, the elimination overflowed, and the error spoke of two points at the
  same place with LAMBDA 0.  The system is divided by its largest diagonal: LAMBDA goes up to 1e300 (at 1e200, the
  least squares plane), and a singular system with LAMBDA above 0 has its own message.

**Identifiers given twice, coordinates out of range, the cost of kriging.**  An identifier given twice (tid, cid or
pid) is now one error that names it, and its rows are left out.  A longitude outside [-180, 180] or a latitude
outside [-90, 90] is refused (it was projected to some place), in lot 3 and in the operators of lots 1 and 2 that
take lon and lat (geo_mean_center, geo_std_distance, geo_std_ellipse, geo_kde_bandwidth, the centres of geo_kde,
geo_kest, geo_quadrat_test, geo_idw_points and geo_variogram).  Kriging refuses more than 20,000,000,000 for the sum over the targets of n³ + 120,000:
the fixed part per target holds the limit for small n, where the time per unit of n³ grows (the review measured
30 points and 660,000 targets, 820 s, under a bound on n³ alone; they are now refused at once).  The worst cases
allowed take 158 s (136,054 targets of 30 points) and 381 s (737 targets of 300 points); the memory reaches 4.4 GB at the limit of 20,000,000 pairs.

**Sums sorted by themselves, and super db checked against super -c.**  The parallel plan of `super db` splits an
aggregate that follows a fork and a sort into partials, one per branch, and puts their arrays end to end in the
order of the branches: collect then keeps the sorted order only within a branch (`super -c` is not affected).  The rule
"sort, then collect, then _gs_sum" was therefore fragile.  Every array that comes from a collect is now summed with
`_gs_fsum` (geo.spq: sorted, then summed pairwise, the function of the types' branch; `_gs_sum` moves to geo.spq
with it), and every collected array whose order matters is sorted again after the aggregate (the pairs of
geo_moran_mc, its simulated values, the bins of geo_variogram_fit, the neighbours of geo_emerging_hotspots, the
points of geo_tps_points, the bandwidths of geo_relrisk_bw, by their index k: `sort this` orders a record with a float field by
its bytes, not by its value); the sorts before the aggregates no longer matter for
the sums (three that only ordered a collected array are gone; the others stay, for now: they cost little).  geo_idw breaks the ties of its pairs by v after d and tid.
`validation/geostat/determinism.sh` runs under `LC_ALL=C` (it failed in fr_CA) and compares the output of `super
db`, on a lake of several objects and its default parallelism, with a reading in order: `super -c` on the same rows
for geo_krige_cv and geo_idw_points, a lake of one object for geo_moran, geo_geary and geo_lisa_perm (they read the
pool geo_weights, which `super -c` reads again for each input row inside an operator): the same bytes.  The sums of
geo_variogram move in their last bits (now summed in sorted order); on the example of geo_krige, whose fit is not
unique (one bin under the range: the same weighted error, 0.0054342759134106, for a family of models), the fit moves
from nugget 44.8, psill 232.2, range 4613 to 27.8, 249.3, 4443.

**Changed in lot 2.**  [geo_idw and geo_idw_points](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_idw.html) sum their weights with `_gs_sum`
(pairwise, in the order of the points) instead of the aggregate's sum, as every other sum of the library, and their
weights are relative to the nearest point (above).  Against the published lot 2, on the 150 predictions of
`validate2.sh` (30 targets, 5 configurations), 95 move, by 2.6e-15 at most; the review measured 3.7e-15 at worst
on its own targets.  geo_idw_cv gives the same bytes as geo_idw.  EPSG 900913, the old code of Web Mercator, was
accepted by [geo_kest](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_kest.html), [geo_quadrat_test](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_quadrat_test.html),
[geo_variogram](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_variogram.html) and geo_idw_points, which refused 3857: it is refused too,
with a message that names it.  geo_idw_points refuses a tid or a cid given twice, as the operators of lot 3 (one
error that names it; its rows are left out).

### Tables read on the branch main, under super db only

**What was wrong, and when.**  68 operators read tables of the database, directly or through another operator:
the weights of the spatial statistics (geo_weights), the points of geo_prepare_knn (geo_knn_points,
geo_knn_counts), the tables of geo_prepare (geo_cells, geo_bands, geo_boxes, geo_rings, geo_edges, geo_contacts),
and those of geo_intersection_area, geo_de9im, geo_validate, geo_simplify, geo_build, geo_overlay and geo_geocode.
Under `super db`, where these names are tables, every result was right, and the examples of this book are
unchanged.  Under `super -c`, a name is a file of the current directory: when files of these names existed (tables
exported, say), SuperDB reread the file once per input row wherever the read follows the input (in the body of an
operator, in a branch of fork, on the right of a join), and the results were wrong, without an error: 24 of the
book's 47 queries that call these operators, rerun under `super -c` on the tables exported to files, gave wrong
numbers (Moran's I with each pair of weights counted once per district, densities of geo_kde 450 times too large,
relations and areas wrong).  Without such files, `super -c` stopped with "file does not exist".

**Now.**  Every read of a table in the library is `from <table>@main`: under `super db`, the same rows (the branch
`main`, the one `load` writes to unless `-use` names another); under `super -c`, the query stops before it reads
anything, with this error, for geo_moran for one:

```
unknown argument "commit" in geo-stats.spq at line 280, column 30:
```

The introduction of each family concerned says so.  `validation/join/check.sh` checks that every read of a table is
pinned to `main`, that each of the 68 operators is refused under `super -c` and compiles under `super db`, and that
each of the 47 queries of the book is refused under `super -c` (before: all of them ran or failed otherwise).

### geo_intersection_area: invalid polygons

**A wrong area is now an error.**  [geo_intersection_area and geo_area_shares](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_intersection_area.html)
take valid polygons.  Given a MultiPolygon whose parts share an edge (common in simplified or dissolved layers), they
gave areas many times too large: 968,179 km² for a municipality of 57,537 km² in a region of 380,560 km², 253,189 km²
for a rectangle of 4,266 km² across the shared edge of two squares.  The two copies of the shared edge, one in each
direction, broke the alternation of the crossings (entering, leaving) on which the measure rests.  Parts that
overlap gave areas too small, without a word (1,707 km² for 4,266).

- **Shared edges.**  An edge and its exact reverse in one polygon are left out, in pairs (of nf copies one way and nr
  the other, min(nf, nr) pairs go), and a ring cut that way is followed piece by piece: the polygon is measured as
  the union of its parts (`ST_Union`).  Crossings at one point are taken leaving before entering, so parts that
  share only part of an edge are measured as their union too, to about 1e-5.
- **The depth, checked.**  Along each chain of a's boundary the crossings of b's boundary must alternate between
  entering and leaving, from the depth found at one of its edge ends (and the same for b against a).  A depth of 2 or
  -1 (parts that overlap, a part twice) gives an error value in place of the row:
  `geo_intersection_area: depth 2 or -1 in polygon b (...)`, with the pair, the layer and the fid.  `geo_length_in`
  checks the same.  Not seen: a part inside another part that no boundary crosses (see the reference page).
- **The antimeridian.**  A polygon that reaches both -180 and 180 degrees is refused (it gave 1,231 km² for 3,693).
- **The excess, a net.**  An area of a ∩ b above the smaller polygon by more than 1 % and 1 m² is an error too
  (`... exceeds the smaller of the two areas by more than 1 %`, with the three areas).  The slack is for long edges:
  a crossing lies on the straight line in longitude and latitude, the area is that of the geodesic, so a valid pair
  can exceed by 0.12 % (a municipality of 4 vertices in its region; SpatiaLite gives the same ratio).  The areas of
  a and b are summed sorted, then pairwise (`_gs_fsum`, now in `geo.spq` with `_gs_sum`).

On valid layers the areas are unchanged: on eight layers of Quebec (the MRNF's municipalities, MRC, regions,
boroughs and metropolitan communities crossed with one another, the CPTAQ agricultural zones in the municipalities,
the federal polling divisions crossed with the provincial sections), no row is an error and every area is the same
to 0.003 m²; the lengths of geo_length_in too.  The peak memory of the measuring query grows by 0 % to 30 %
(2.47 to 2.91 GB on the 2025 polling sections).
Tests: `validation/fixes`, L15 to L18 (fifteen valid and invalid inputs in `area-cases.jsonl`, each giving the area
of its valid form or an error, but one: the known limit).

## Spatial statistics, lot 2

New operators, each checked against R: [geo_moran_mc, geo_lisa_perm](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_moran_mc.html) (spdep),
[geo_kest](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_kest.html) and [geo_quadrat_test](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_quadrat_test.html)
(spatstat), [geo_geary](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_geary.html), [geo_joincount](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_joincount.html)
and [geo_lee](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_lee.html) (spdep), [geo_idw, geo_idw_points](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_idw.html) and
[geo_variogram, geo_variogram_fit](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_variogram.html) (gstat),
[geo_gwss](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_gwss.html) and [geo_gwr, geo_gwr_bw](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_gwr.html) (GWmodel),
[geo_emerging_hotspots](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_emerging_hotspots.html) (sfdep), and the chi-squared distribution
([geo_chisq_sf, geo_chisq_cdf](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/functions/geo_norm.html#the-chi-squared-distribution)).

**Planar operators: metres only.**  The operators that project the points to an EPSG
([geo_kest](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_kest.html), [geo_quadrat_test](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_quadrat_test.html),
[geo_variogram](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_variogram.html) and [geo_idw_points](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_idw.html)) take a
projection in metres, such as Quebec Lambert (32198), MTM or UTM; an EPSG in degrees (4326, 4269, 4617) is refused
with one error, and so is Web Mercator (3857): its scale is 1 / cos(latitude), its areas 2.1 times too large in
Quebec.

**Emerging hot spots: ArcGIS's rules.**  geo_emerging_hotspots classes the places by ArcGIS Pro's definitions;
geo_emerging_hotspots_rules with `"sfdep"` keeps sfdep's rules, quirks included, to compare with R (a weakening
cold spot is an intensifying hot spot there).

**Non-finite values refused.**  A value +Inf or -Inf, or beyond ±1e150 where it enters sums of squares (a square
overflows float64), is given back as an error and left out, as NaN already was; a statistic that is not a finite
number gives an error, never a rank or a p-value.  Weights that sum to 0 (S0 = 0) are refused by geo_moran_mc and
geo_geary; in geo_lisa_perm, a unit whose weights are all 0 is an island (p_sim null).  No output of geo_moran,
geo_lisa, geo_gi, geo_gi_star, geo_geary, geo_joincount or geo_lee holds a NaN or an infinite number: such a
statistic (subnormal weights, for one) is one error.  Weights so small that their squares are subnormal (a sum of
squares below 2.2e-308, from weights below about 1.5e-154) are refused: by geo_moran and geo_geary as one error
(S1), by geo_lisa, geo_lisa_perm and geo_gi for each unit concerned (they gave a variance 0, or a z from a few
digits, without an error); geo_gi_star, which adds the weight 1 of the unit itself, is computed.  The values are brought near 1 by a power of 2 before their
squares and fourth powers are summed: the statistics, which do not depend on the scale, are the same to the bit,
and values near 1e80 or 1e-200 no longer overflow or underflow (geo_lee gave L = 0 from about 1e78, geo_moran and
geo_geary a variance NaN at 1e80).

**Published operators of lot 1 that now refuse +Inf and -Inf**, as they refused NaN: [geo_moran, geo_lisa,
geo_gi and geo_gi_star](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_moran.html) (and the values beyond ±1e150), and, through `_gp_xy` and
`_gp_num`, [geo_mean_center](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_centrography.html) and the other centrographic operators, and the
KDE ([geo_kde, geo_kde_sum, geo_kde_bandwidth](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_kde.html)), for their coordinates, weights and
parameters.  The row at fault is an error, and the others are computed.  For one, geo_gi_star on 1, 2, 4, 3, 6, +Inf
over a chain gave, on every row, `e_g:NaN` and `var_g:NaN` (and `g:NaN` on two), with null z and p; it now gives an
error for the sixth row and, for the five others, their statistics computed without it.

**Fixed in lot 1.**  [geo_weights_row](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_weights.html) gave w 0 for integer weights (an integer
division); it now gives w / (sum of the row) as a float.

**Results reproducible to the last bit.**  The statistics of lot 1 ([geo_moran, geo_lisa, geo_gi,
geo_gi_star](https://gillesclement1.github.io/superdb-spatial-extension/super-sql/operators/geo_moran.html)) and of lot 2 could change in their last digit from one run to the
next on the same data: a floating-point sum depends on its order, and the order of a join's output and the
batching of the rows change between runs (the engine's sum also depends on the batching).  geo_geary and geo_lee
gave two or three different outputs in 30 runs on the 1,281 municipalities of Quebec.  The extension now sorts
before every sum that follows a join or a fork and adds the values pairwise, in that order, itself: the same query
on the same data gives the same bytes, on every run.  The values move by a few parts in 1e11 at most from those of the
previous versions (1.1e-11 for geo_lisa on the municipalities), the effect of the new order of the additions; a test runs the operators many times on
one layer and compares the outputs.
