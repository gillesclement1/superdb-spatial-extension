# Changes

What each version brings, in short.  For each change, the measures, the edge cases and how it was checked are in
the [changelog on GitHub](https://github.com/gillesclement1/superdb-spatial-extension/blob/main/CHANGELOG.md).
Version 2.0.0 is the only numbered release; the other changes are dated by the commit that brought them to `main`.

The entries before 3.0 keep the names of their time (`st_area`, `geo_knn`, …); their names in 3.0 are in
[The Two Packages](getting-started/packages.md#from-2x-names-to-30-names).

Each entry sorts its items under the same headings, those that apply:
- **New**: functions, operators and pages;
- **Changed**: what an existing query may notice (another output, an error where there was a result); a script or
  a test may need an update;
- **Improved**: the same results, faster or in less memory;
- **Fixed**: wrong results corrected; those that came without an error are also in the table below;
- **Limits**: what is known not to work yet.

## 3.0.0 (prototype), 2026-12-29: two packages, `spatial` and `postgis`

A prototype, on the branch `package`, for SuperDB with packages
([superdb/super#7807](https://github.com/superdb/super/pull/7807), not merged yet); `main` stays on 2.x.

**Changed**
- The library is a SuperSQL package, `spatial`: a query loads it with `import spatial`, no longer with a list of
  `-I` files, and names its members `spatial.area`, `spatial.knn`, `spatial.Point`, … without the prefixes `st_`,
  `geo_`, `geo9_` and `GEO_`.  Every name of 2.x has a new one, listed in
  [The Two Packages](getting-started/packages.md#from-2x-names-to-30-names); 24 do not follow the rule
  (`geo_area` becomes `spatial.areas`, `geo9_intersects` becomes `spatial.im_intersects`, …).
- Types are named by the package in results: `spatial.Point`, `<"spatial.Point">`.  Typed layers stored by 2.x are
  not read as such by 3.0.
- The tables `geo_contacts` and `geo9_contacts` are now `contacts` and `de9im_contacts`.
- Error messages name the function by its 3.0 name (`spatial.typed: …`).

**New**
- The package `postgis` (directory `postgis/`): the 114 PostGIS names of 2.x (`st_area`, `st_contains`, …) on top of
  `spatial`, for PostGIS habits and a migration one step at a time.
- A package has its own scope: a constant declared by a query no longer hides a field of the library, so the rule
  "declare your own constants inside parentheses" is not needed with `import`.
- [Installation](getting-started/install.md) for SuperDB with packages, and [The Two Packages](getting-started/packages.md).

**Limits**
- The Go engine of the pull request stops on the named geometry types, and the library needs functions of the
  experimental Rust engine, which has no imports yet: most of the library cannot run through `import` until it does.
  The examples of this book run on the Rust engine through an emulator of `import`.
- The figures of the book still show the names of 2.x.

## Results to Compute Again

These defects gave wrong results **without an error**.  A result computed before the fix, in the situation of the
second column, should be computed again; other results are not affected.

| Results | Wrong when | Fixed on `main` | Versions affected |
|---|---|---|---|
| `st_contains`, `st_within`, `st_covers`, `st_coveredby`, `st_intersects`, `st_disjoint` of a point and a polygon | the polygon is in projected coordinates (metres) | [`842c884`](https://github.com/gillesclement1/superdb-spatial-extension/commit/842c884), 2026-12-25 | 2.0.0 and earlier |
| `st_area`, `st_length`, `st_perimeter`, `st_distance`, `st_distancespheroid`, `st_dwithin`, `st_distancesphere`, `st_closestpoint`, `st_shortestline` | the geometry is in projected coordinates | [`31a3655`](https://github.com/gillesclement1/superdb-spatial-extension/commit/31a3655), 2026-12-25 | 2.0.0 and earlier |
| `st_azimuth`, `st_project`, `st_lineinterpolatepoint`, `st_linesubstring`, `st_linelocatepoint`, `st_segmentize`, and the operators `geo_area`, `geo_near_boxes`, `geo_point_distance` | the geometry is in projected coordinates | [`6010b8c`](https://github.com/gillesclement1/superdb-spatial-extension/commit/6010b8c), 2026-12-26 | 2.0.0 and earlier |
| [st_makepolygon](super-sql/functions/st_constructors.md#spatialmakepolygon), and the area, length or tests computed from its polygon | the line is not closed, or has fewer than four positions; now an error | [`216a808`](https://github.com/gillesclement1/superdb-spatial-extension/commit/216a808), 2026-12-26 | 2.0.0 and earlier |
| [geo_knn, geo_knn_others](super-sql/operators/geo_knn.md), [geo_dbscan, geo_cluster_within](super-sql/operators/geo_dbscan.md), [geo_voronoi, geo_delaunay](super-sql/operators/geo_voronoi.md), and every statistic computed from their neighbours | the points are in projected coordinates; now an error | [`216a808`](https://github.com/gillesclement1/superdb-spatial-extension/commit/216a808), 2026-12-26 | 2.0.0 and earlier |
| [geo_locate](super-sql/operators/geo_locate.md), [geo_validate](super-sql/operators/geo_validate.md), [geo_intersection_area, geo_area_shares](super-sql/operators/geo_intersection_area.md), [geo_relate](super-sql/operators/geo_relate.md) and the other operators that read the tables of `geo_prepare`, `geo_prepare_locate`, `geo_prepare_valid`, `geo_prepare_area` or `geo_prepare_lines` | the polygons or lines were prepared in projected coordinates; now an error | [`3842658`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3842658), 2026-12-26 | 2.0.0 and earlier |
| `geo_intersection_area`, `geo_area_shares` | several layers were prepared by `geo_prepare_area` in one query (a ring could take the orientation of another layer's ring) | [`3842658`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3842658), 2026-12-26 | 2.0.0 and earlier |
| [st_geomfromtext, st_geomfromewkt](super-sql/functions/st_formats.md#spatialgeomfromtext), [st_geomfromwkb, st_geomfromewkb](super-sql/functions/st_binary.md#spatialgeomfromwkb-spatialgeomfromewkb), and the area, length or tests computed from what they read | a ring is not closed, or has fewer than four positions; now an error | [`3842658`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3842658), 2026-12-26 | 2.0.0 and earlier |
| any function of the library | the query declares a constant at its top level with the name of a field the library uses (`const b = …`); declare constants between parentheses ([Installation](getting-started/install.md#the-library)) | remedy documented in [`3842658`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3842658), 2026-12-26 | 2.0.0 and earlier |
| `st_intersects`, `st_covers`, `st_disjoint` of a point and a polygon | the polygon is in projected coordinates and carries a stored bounding box (`st_addbbox`), and the point lies within a centimetre outside that box | [`6b265b8`](https://github.com/gillesclement1/superdb-spatial-extension/commit/6b265b8), 2026-12-26 | `main` from 2026-12-25 (`842c884`), not 2.0.0 |
| `geo_intersection_area`, `geo_area_shares` | a MultiPolygon's parts share an edge (areas many times too large), or overlap, or a polygon crosses the antimeridian; now right for shared edges, and an error for the other two | [`c2586ef`](https://github.com/gillesclement1/superdb-spatial-extension/commit/c2586ef), 2026-12-23 | earlier than 2.0.0 |
| the operators that read prepared datasets (weights, spatial index, nearest neighbours) | run under `super -c` in a directory holding files of the tables' names | [`d7c1e6a`](https://github.com/gillesclement1/superdb-spatial-extension/commit/d7c1e6a), 2026-12-23 | earlier than 2.0.0 |
| [geo_weights_row](super-sql/operators/geo_weights.md), and every statistic computed from its weights | the weights are integers (they came out 0) | [`3ac5f9e`](https://github.com/gillesclement1/superdb-spatial-extension/commit/3ac5f9e), 2026-12-22 | spatial statistics, lot 1, earlier than 2.0.0 |

## 2026-12-26: wrong results without an error, now errors

**Fixed**
- [st_makepolygon](super-sql/functions/st_constructors.md#spatialmakepolygon) of a line that is not closed, or of fewer
  than four positions, gave a polygon, and `st_area` a wrong area without an error (a triangle of 42.4 km² with its
  last position left out: 25 745 km²).  It is now the error of `st_polygon`, as in PostGIS.
- The readers of WKT and WKB, [st_geomfromtext and st_geomfromewkt](super-sql/functions/st_formats.md#spatialgeomfromtext),
  [st_geomfromwkb and st_geomfromewkb](super-sql/functions/st_binary.md#spatialgeomfromwkb-spatialgeomfromewkb), now refuse a
  ring that is not closed or has fewer than four positions, with an error that names the function, as PostGIS does.
  `st_geomfromgeojson` still reads such a ring as it is, as PostGIS's `ST_GeomFromGeoJSON` does: check a layer with
  [geo_validate](super-sql/operators/geo_validate.md).
- [geo_prepare_knn, geo_knn, geo_knn_others](super-sql/operators/geo_knn.md),
  [geo_dbscan, geo_cluster_within](super-sql/operators/geo_dbscan.md),
  [geo_voronoi and geo_delaunay](super-sql/operators/geo_voronoi.md) took projected coordinates (metres, such as
  EPSG:32198) for degrees, and gave wrong neighbours, distances, clusters and cells without an error.  A point whose
  `lon` is not within [-180, 180] or whose `lat` is not within [-90, 90] is now an error that names its row, as in the
  statistics operators; `geo_prepare_knn` leaves it out of the tables.  Convert a projected layer with
  `st_transform` first.  In longitude and latitude the answers are the same as before.
- The other prepared operators took projected coordinates for degrees too, without an error:
  [geo_locate](super-sql/operators/geo_locate.md) found no polygon for a point inside one,
  [geo_validate](super-sql/operators/geo_validate.md) found the hole of a 100 km square outside its shell, and
  [geo_intersection_area](super-sql/operators/geo_intersection_area.md) found no intersection.  `geo_prepare`,
  `geo_prepare_locate`, `geo_prepare_valid`, `geo_prepare_area` and `geo_prepare_lines` now refuse a polygon or a line
  with a position outside [-180, 180] × [-90, 90], with an error that names it, and leave it out of the tables.
- `geo_prepare_area` of several layers in one query could orient a ring from the rings of the same number in the
  other layers, and give an error or a wrong area; each layer is now oriented on its own.
- `geo_knn` and `geo_knn_others` with N = 0 stopped the query; they now give the error on N.
- A constant declared at the top of a query (`const b = 1`) replaces the field of the same name inside the library,
  which shares the query's scope: `st_contains` could give a wrong answer.  Declare your constants between
  parentheses (see [Installation](getting-started/install.md#the-library)).
- With a [stored bounding box](super-sql/functions/st_bbox.md#the-stored-bounding-box) on a polygon in projected
  coordinates, the box test rounded the point and the box on the grid of 1e-7, while the exact test of projected
  coordinates works to the centimetre: a point less than a centimetre outside the box was outside for the box test
  and on the boundary for the exact test, and `st_intersects`, `st_covers` and `st_disjoint` answered differently
  with and without `st_addbbox`.  The box test now uses the grid of the exact test.  The validation case of a
  projected square and seven points around it gave 3 differences; it gives none.  Commit `6b265b8`.

## 2026-12-25: stored bounding box, threads, generic array primitives (needs the experimental engine)

Not a release: the library on `main` needs the experimental engine, `superdb/super` at `4d8853bce` with the patches
of the branch `spatial-engine` (see [Installation](getting-started/install.md)).

**New**
- [st_addbbox, st_dropbbox and st_hasbbox](super-sql/functions/st_bbox.md#spatialaddbbox) store, remove and test the
  member `bbox` of GeoJSON (RFC 7946, section 5).
- With a stored bbox, `st_contains`, `st_within`, `st_covers`, `st_coveredby`, `st_intersects`, `st_disjoint` and
  `st_dwithin` rule out a point outside the box without the exact computation, and `st_xmin` to `st_expand` read the
  box (see [The Stored Bounding Box](super-sql/functions/st_bbox.md#the-stored-bounding-box)).
- [Spatial Indexing the ADM Way](spatial-indexing.md): what the stored box, a sorted layer and the zone maps give
  today, and what is left to do.

**Changed**
- **The same answers, errors included**, with and without a stored bbox (`validation/bbox/validate.sh`).
- **The box is trusted**: a bbox that does not hold its geometry gives wrong answers.  Recompute it with `st_addbbox`
  after changing the coordinates, or remove it with `st_dropbbox`.
- **geo_knn, geo_knn_others and geo_dbscan give their rows sorted** (by `pid`, then `rang`), whatever the number
  of threads.
- **The measures, the point-in-polygon predicates, WKB and the affine transformations need the experimental
  engine**: on an official build, a query that calls them stops with `no such function`.

**Improved**: with `SUPER_THREADS=2`, the point-in-polygon tests, areas, lengths and `st_dwithin` run 1.4 to 1.7
times faster, for about the same CPU time; with a stored bbox, 50 000 points against the box of Montréal take 0.03 s
instead of 2.15 s (see [Benchmarks](benchmarks.md#summary-by-family)).  `geo_point_on_surface` computes each
geometry by a function of its row instead of joins, so the rows spread over the threads: on 13 340 multipolygons,
0.25 s instead of 0.55 s on 2 threads and 0.15 s instead of 0.51 s on 14, with the same points; the limit of 4,096
crossings of the scan line per polygon is gone.  `st_extent`, `st_xmin` to `st_ymax`, `st_envelope` and `st_expand`
take the box of each geometry without copying its positions into one array: `st_extent` over 98 groups of
multipolygons, 0.10 s instead of 0.14 s on 2 threads, with the same boxes.  `st_affine`, `st_translate`, `st_scale`,
`st_rotate` and `st_rotate_origin` move each position by a function of arithmetic alone, which the engine of
2026-12-26 evaluates in one pass: on 13 340 multipolygons with 2 threads, `st_affine` takes 0.16 s instead of 0.20 s
and `st_rotate` 0.13 s instead of 0.16 s, with the same coordinates.  `geo_area` computes the edges of each ring
by `map`, which the engine of 2026-12-26 (patches 44 to 47) evaluates in one pass, and sorts them as a vector: on
13 340 multipolygons with 2 threads, 0.88 s instead of 0.93 s, with the same areas.  The pairwise sum (`_gs_sum`) adds the same
values in the same order level by level, in about 2 log2(n) calls instead of 2n, and the shape of the sum depends on
the length alone, which the engine of 2026-12-26 (patch 49) computes once per length: on 2 threads, the Moran index
on k nearest neighbours takes 0.30 s instead of 1.33 s, the standard deviational ellipse 0.41 s instead of 1.10 s
and the kernel bandwidth 0.28 s instead of 1.15 s, with the same results.  The bands of the polygons that the
point-in-polygon predicates prepare take each edge's first and last band by `map`.

**Fixed** (see [Results to Compute Again](#results-to-compute-again))
- `st_contains`, `st_within`, `st_covers`, `st_coveredby`, `st_intersects` and `st_disjoint` of a point and a
  polygon in projected coordinates (metres, such as EPSG:32198) gave wrong answers without an error: on the 1e-7
  grid of degrees, the products of the exact test overflowed `int64`.  A polygon with a coordinate beyond 360 now
  has a grid of its own scale (the centimetre for metres), and the answers are exact; in longitude and latitude
  they are the same as before (see [st_* predicates](super-sql/functions/st_predicates.md)).  Commit `842c884`,
  2026-12-25.
- The measures `st_area`, `st_length`, `st_perimeter`, `st_distance`, `st_distancespheroid`, `st_dwithin`,
  `st_distancesphere`, `st_closestpoint` and `st_shortestline` on projected coordinates (metres, such as EPSG:32198)
  were geodesic on values taken for degrees, and wrong without an error.  A geometry with a coordinate beyond 360 is
  now measured in the plane, in the units of its coordinates, as PostGIS on `geometry`; in longitude and latitude the
  answers are the same as before.  Known limit: projected coordinates all within 360 are taken for degrees (see
  [st_* measures](super-sql/functions/st_measures.md)).  Commit `31a3655`, 2026-12-25.
- The same rule for what was still geodesic on projected coordinates: `st_azimuth`, `st_project`,
  `st_lineinterpolatepoint`, `st_linesubstring`, `st_linelocatepoint`, `st_segmentize` and the operators `geo_area`,
  `geo_near_boxes` and `geo_point_distance` are planar on a geometry with a coordinate beyond 360, as PostGIS on
  `geometry`; in longitude and latitude the answers are the same as before.  Commit `6010b8c`, 2026-12-26.

**Limits**: the zone maps do not prune on the elements of an array, so a filter on `bbox` reads every frame; layers
are not sorted by a spatial key at load.  With a projected layer, the operators of intersection areas
(`geo-area.spq`) are still geodesic and expect longitude and latitude; `geo_knn`, `geo_dbscan` and the Voronoi
operators, which also expected them, refuse such a layer with an error since 2026-12-26 (see below).

## Version 2.0.0, 2026-12-23: named types for the kinds of geometry

**New**
- Each kind of geometry has its own named type, in a new file, `geo-types.spq`.  A layer stored typed takes half
  the memory for polygons.
- [geo_typed and geo_untyped](super-sql/typed-geometries.md) go from GeoJSON to the typed form and back, foreign
  members included; `geo_typed_as` types a column read back from Parquet or Arrow.
- `geo_kind`, `geo_coords`, `geo_parts` and `geo_foreign` read a geometry in either form.

**Changed**
- **One more file to include**: add `-I geo-types.spq` to a command that lists its files (see
  [Migrating to 2.0](migration-2.0.md)).
- **Every function takes either form**, and a geometry computed from an argument keeps its form: a query on
  GeoJSON layers gives the same JSON as before.
- **Constructors and readers return the typed form** (`st_point`, `st_geomfromtext`, `geo_hex_bin`, …).  For
  GeoJSON, use `geo_untyped` or `st_asgeojson` (see
  [What the constructors return](migration-2.0.md#what-the-constructors-return)).
- **Invalid geometries are refused** with one error, `{message, on}`, in every function.  A `null` bbox or member
  is read as absent.
- **Areas give the same bytes on every run**, and their rows come in the order of `a, b`.

**Improved**: on a layer stored typed, 2.0 runs at the speed of 1.x, in the same memory (over 115 operations, 0.98 of its time
and 0.99 of its memory, in geometric mean); on GeoJSON layers it takes 13 % more time and 11 % more memory, mostly in
small functions, where checking and typing each argument costs more than the computation (see [2.0 against 1.x](https://github.com/gillesclement1/superdb-spatial-extension/blob/main/BENCHMARKS.md#extension-20-against-1x)).

**Limits**: the typed form stays inside SuperDB; a page, a file or a model that expects GeoJSON gets it through
`geo_untyped`.

## Spatial statistics, lot 3, and two fixes (2026-12-23, merged at `c2586ef`, part of 2.0.0)

**New**: operators, each checked against R (largest relative gap: 2e-10):
- kriging and its cross-validation: [geo_krige_points, geo_krige_cv and geo_idw_cv](super-sql/operators/geo_krige.md)
  (gstat);
- relative risk and its bandwidth: [geo_relrisk and geo_relrisk_bw](super-sql/operators/geo_relrisk.md) (spatstat);
- the thin plate spline: [geo_tps_points](super-sql/operators/geo_tps.md) (fields).

**Changed**
- **Tables of the database are read under `super db` only** (merged at `d7c1e6a`).  The 68 operators that read prepared datasets (weights,
  spatial index, nearest neighbours) now read them on the branch `main`.  Under `super -c`, they stop with an error
  instead of giving wrong results.  Under `super db`, results are unchanged.
- **The same results, to the bit, on every run.**  This now also holds for the parallel plan of `super db`.
- **Bad inputs are refused.**  An identifier given twice, or a longitude or latitude out of range, gives one error
  that names it.  This applies to lots 1 to 3.
- **EPSG 900913**, the old code of Web Mercator, is refused by the planar operators, as 3857 already was.
- **geo_idw and geo_idw_points** move by 3e-15 at most.

**Fixed** (see [Results to Compute Again](#results-to-compute-again))
- **geo_intersection_area and geo_area_shares** give an error instead of a wrong area.  This happens when the parts
  of a polygon overlap, or when a polygon crosses the antimeridian.  Parts that only share an edge are now measured
  right; before, they gave areas many times too large.
  On valid layers, the areas are unchanged.

**Limits**: kriging takes at most 300 points per target, and the spline at most 500 points.

## Spatial statistics, lot 2 (2026-12-22, on `main`, part of 2.0.0)

**New**: operators, each checked against R:
- spdep: [geo_moran_mc, geo_lisa_perm](super-sql/operators/geo_moran_mc.md), [geo_geary](super-sql/operators/geo_geary.md),
  [geo_joincount](super-sql/operators/geo_joincount.md) and [geo_lee](super-sql/operators/geo_lee.md);
- spatstat: [geo_kest](super-sql/operators/geo_kest.md) and [geo_quadrat_test](super-sql/operators/geo_quadrat_test.md);
- gstat: [geo_idw, geo_idw_points](super-sql/operators/geo_idw.md), [geo_variogram, geo_variogram_fit](super-sql/operators/geo_variogram.md);
- GWmodel: [geo_gwss](super-sql/operators/geo_gwss.md), [geo_gwr, geo_gwr_bw](super-sql/operators/geo_gwr.md);
- sfdep: [geo_emerging_hotspots](super-sql/operators/geo_emerging_hotspots.md), with ArcGIS Pro's rules by default;
- the chi-squared distribution: [geo_chisq_sf, geo_chisq_cdf](super-sql/functions/geo_norm.md#the-chi-squared-distribution).

**Changed**
- **Planar operators take a projection in metres.**  Degrees (4326, 4269, 4617) and Web Mercator (3857) are refused.
- **Infinite values are refused.**  +Inf, -Inf and values beyond ±1e150 give an error for their row, as NaN already
  did, in lot 1 too.  No statistic is NaN or infinite.
- **The same results, to the bit, on every run.**  Values move by 1e-11 at most from earlier versions.

**Fixed** (see [Results to Compute Again](#results-to-compute-again))
- **[geo_weights_row](super-sql/operators/geo_weights.md)** (`3ac5f9e`): it gave 0 for integer weights, since lot 1.
