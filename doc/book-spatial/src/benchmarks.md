# Benchmarks

| | |
|---|---|
| **Last updated** | 2026-12-25 |
| **Measured** | 2026-12-24 (statistics: 2026-12-22) |
| **SuperDB** | Rust engine of [superdb/super](https://github.com/superdb/super) at commit [`4d8853bce`](https://github.com/superdb/super/commit/4d8853bce), with 20 patches not yet merged (see [Engine](#engine)) |
| **Extension** | library at commit [`161e1d0`](https://github.com/gillesclement1/superdb-spatial-extension/commit/161e1d0) (branch `fix/snap-half-open`, after 2.0.0) |
| **DuckDB** | 2.0.1 with the `spatial` extension, 14 threads |
| **PostgreSQL** | 19.0 with PostGIS 3.7.0 (GEOS 3.15.1, PROJ 9.9.0), at most 2 parallel workers per query |
| **Machine** | one laptop: Apple M4 Max, 14 cores, 36 GB, macOS |

This page compares the extension with DuckDB and PostGIS, family by family, on the same data and with the same
answers.  It is written for the SuperDB team, who can see where the engine spends the time, and for users, who can
see what the figures mean for the [Common uses](#impact-on-common-uses) of the book.  It is kept up to date: each new
measurement adds a line to the [log](#log) and replaces the tables.

The figures are observed, not guaranteed.  They are medians of 3 runs on one machine that was running other work at
the same time (load average 3.4 to 9.4).

## Summary by Family

**Ratio** = SuperDB time ÷ the other system's time, wall clock.  Below 1, SuperDB is faster.  Each ratio is the
geometric mean over the operations of the family that both systems ran with the same answer on every row.  An
operation counts as **ahead** below 0.8, **level** from 0.8 to 1.25, and **behind** above 1.25.  The totals add the
times of those same operations.  The memory ratio is the geometric mean of the peak memory ratios.

### Against DuckDB, 14 Threads Each

| Family | Operations measured | Compared | SuperDB, 14 threads (s) | DuckDB, 14 threads (s) | Time ratio (geo. mean) | Memory ratio (geo. mean) | Ahead / level / behind |
|---|---:|---:|---:|---:|---:|---:|---|
| [Joins and relations](#joins-and-relations) | 6 | 1 | 3.27 | 12.80 | 0.26 | 3.92 | 1/0/0 |
| [Predicates](#predicates) | 7 | 6 | 0.49 | 0.61 | 0.82 | 0.76 | 4/1/1 |
| [Neighbours and clusters](#neighbours-and-clusters) | 3 | 0 | — | — | — | — | — |
| [Measures](#measures) | 16 | 9 | 4.38 | 3.29 | 1.56 | 2.90 | 2/2/5 |
| [Transformations](#transformations) | 9 | 6 | 1.26 | 0.87 | 1.62 | 2.21 | 2/0/4 |
| [Constructors and accessors](#constructors-and-accessors) | 14 | 13 | 2.78 | 1.20 | 1.80 | 0.82 | 1/2/10 |
| [Overlay and build](#overlay-and-build) | 5 | 0 | — | — | — | — | — |
| [Reading formats](#reading-formats) | 5 | 4 | 11.08 | 0.57 | 17.05 | 2.73 | 0/0/4 |
| [Writing formats](#writing-formats) | 9 | 2 | 1.28 | 0.27 | 5.15 | 2.09 | 0/0/2 |
| **All** | 74 | 41 | 24.54 | 19.61 | 1.92 | 1.51 | 10/5/26 |

### Against PostGIS, SuperDB on 2 Threads

PostgreSQL runs a query on at most 2 parallel workers by default, so SuperDB runs on 2 threads here.

| Family | Operations measured | Compared | SuperDB, 2 threads (s) | PostGIS, ≤ 2 workers (s) | Time ratio (geo. mean) | Memory ratio (geo. mean) | Ahead / level / behind |
|---|---:|---:|---:|---:|---:|---:|---|
| [Joins and relations](#joins-and-relations) | 6 | 2 | 7.96 | 62.20 | 0.17 | 6.22 | 2/0/0 |
| [Predicates](#predicates) | 7 | 7 | 0.50 | 0.96 | 0.92 | 1.18 | 1/0/6 |
| [Neighbours and clusters](#neighbours-and-clusters) | 3 | 2 | 7.54 | 5.50 | 1.37 | 7.26 | 0/0/2 |
| [Measures](#measures) | 16 | 15 | 16.75 | 6.16 | 2.38 | 1.92 | 2/2/11 |
| [Transformations](#transformations) | 9 | 8 | 6.85 | 3.05 | 2.63 | 2.26 | 0/1/7 |
| [Constructors and accessors](#constructors-and-accessors) | 14 | 14 | 2.75 | 1.36 | 2.04 | 2.29 | 4/0/10 |
| [Overlay and build](#overlay-and-build) | 5 | 0 | — | — | — | — | — |
| [Reading formats](#reading-formats) | 5 | 5 | 11.39 | 1.22 | 17.51 | 3.89 | 0/0/5 |
| [Writing formats](#writing-formats) | 9 | 9 | 10.67 | 1.03 | 10.51 | 4.03 | 0/0/9 |
| **All** | 74 | 62 | 64.41 | 81.50 | 2.75 | 2.47 | 9/3/50 |

In short:

| Where SuperDB stands | Families |
|---|---|
| Ahead of both | [Joins and relations](#joins-and-relations): 2.7 to 12 times faster |
| Level or ahead, with a stored bounding box | [Predicates](#predicates), point × polygon, when most points fall outside the polygon's box |
| Level on many rows, behind on few heavy rows | [Measures](#measures), [Transformations](#transformations), [Neighbours and clusters](#neighbours-and-clusters) |
| Behind, by a fixed cost per query | [Constructors and accessors](#constructors-and-accessors): queries of 0.04 to 0.6 s, where the others take 0.03 to 0.3 s |
| Far behind | [Reading formats](#reading-formats) (17 times) and [Writing formats](#writing-formats) (5 to 10 times) |
| Not compared | [Overlay and build](#overlay-and-build): the others refuse invalid input or use another algorithm |
| Memory | SuperDB uses more memory in most operations: 1.5 times DuckDB's and 2.5 times PostGIS's, in geometric mean |

## Impact on Common Uses

Each family below says which **Common uses** of the book it covers, what the gap means for them, and where the time
goes in the engine when it is known and measured.  The engine directions are discussed in the public issue
[superdb/super#7879](https://github.com/superdb/super/issues/7879).  The table of every operation of a family is
folded under it.

### Joins and Relations

Covers [geo_locate](super-sql/operators/geo_locate.md), [geo_relate](super-sql/operators/geo_relate.md),
[geo_de9im_staged](super-sql/operators/geo_de9im.md), the [DE-9IM predicates](super-sql/functions/geo9_predicates.md),
and [geo_intersection_area](super-sql/operators/geo_intersection_area.md) (with `geo_area_shares` and
`geo_length_in`).

6 operations. Against DuckDB (1): 3.27 s against 12.80 s, ratio 0.26, memory 3.92. Against PostGIS (2): 7.96 s against 62.20 s, ratio 0.17, memory 6.22.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo_locate` (point in polygon) | 1 M points × 1 334 polygons | 8.04 | 8.00 | 8.04 | — | — | — | — | 1 660 / — / 1 612 / — |
| `geo_relate` (intersects, within) | 1 446 × 1 334 polygons | 3.20 | 3.57 | 3.27 | 12.80 | 9.80 | 0.26 | 0.36 | 1 292 / 330 / 1 290 / 264 |
| `geo_de9im_staged` (matrices) | 1 446 × 1 334 polygons | 3.64 | 4.39 | 4.05 | — | 52.40 | — | 0.08 | 1 752 / — / 1 598 / 202 |
| `geo_intersection_area` | 1 446 × 1 334 polygons | 8.65 | 9.09 | 8.77 | — | — | — | — | 1 752 / — / 1 598 / — |
| `geo_area_shares` | 1 446 × 1 334 polygons | 8.65 | 9.10 | 8.78 | — | — | — | — | 1 752 / — / 1 598 / — |
| `geo_length_in` | 31 688 lines × 1 334 polygons | 6.78 | 7.06 | 6.82 | — | — | — | — | 1 752 / — / 1 598 / — |

</details>

| | |
|---|---|
| **Result** | Ahead of both.  `geo_relate` of 1 446 polygons against 1 334: 3.3 s, against 12.8 s for DuckDB and 9.8 s for PostGIS.  The DE-9IM matrices of the same pairs: 4.4 s on 2 threads, against 52.4 s for PostGIS `ST_Relate`. |
| **Memory** | 1.3 to 1.9 GB at the peak, against 0.2 to 0.3 GB. |
| **Not compared** | `geo_locate` (0.5 % of points placed otherwise on a boundary), `geo_intersection_area` and `geo_area_shares` (GEOS refuses an invalid polygon of the data in both systems), `geo_length_in` (10 lengths of 34 508 differ). |
| **Where the time goes** | A net advantage of SuperDB: the operators work on the tables of edges and bands that [geo_prepare](super-sql/operators/geo_prepare.md) stores in the database.  The times include that preparation.  These operators stay on one thread: the same time on 1, 2 and 14. |
| **For the Common uses** | Relating two whole layers (which parks cross a county limit, which zones share a border, the area of each zone in each municipality) is where the extension is fastest.  Plan 1 to 2 GB of memory for layers of a few thousand polygons. |

### Predicates

Covers the [Predicates](super-sql/functions/st_predicates.md) (`st_intersects`, `st_contains`, `st_within`,
`st_covers`, `st_disjoint`…), [st_dwithin](super-sql/functions/st_measures.md#st_dwithin), and `st_isclosed`,
`st_isempty` of the [Accessors](super-sql/functions/st_accessors.md).

7 operations. Against DuckDB (6): 0.49 s against 0.61 s, ratio 0.82, memory 0.76. Against PostGIS (7): 0.50 s against 0.96 s, ratio 0.92, memory 1.18.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_intersects`, point × polygon ᵇ | 50 000 point × polygon pairs | 0.08 | 0.08 | 0.08 | 0.11 | 0.059 | 0.73 | 1.36 | 53 / 74 / 53 / 47 |
| `st_contains`, point × polygon ᵇ | 50 000 point × polygon pairs | 0.08 | 0.08 | 0.09 | 0.11 | 0.061 | 0.82 | 1.31 | 53 / 75 / 53 / 48 |
| `st_within`, point × polygon ᵇ | 50 000 point × polygon pairs | 0.08 | 0.08 | 0.08 | 0.11 | 0.060 | 0.73 | 1.33 | 52 / 74 / 52 / 53 |
| `st_covers`, point × polygon ᵇ | 50 000 point × polygon pairs | 0.08 | 0.08 | 0.08 | 0.11 | 0.059 | 0.73 | 1.36 | 51 / 74 / 51 / 46 |
| `st_disjoint`, point × polygon ᵇ | 50 000 point × polygon pairs | 0.08 | 0.08 | 0.08 | 0.11 | 0.059 | 0.73 | 1.36 | 52 / 75 / 52 / 46 |
| `st_dwithin`, point × polygon, 1 000 m ᵇ | 50 000 point × polygon pairs | 0.03 | 0.03 | 0.03 | — | 0.639 | — | 0.05 | 51 / — / 51 / 52 |
| `st_isclosed`, `st_isempty` | 13 340 lines | 0.08 | 0.07 | 0.08 | 0.06 | 0.025 | 1.33 | 2.80 | 112 / 99 / 111 / 52 |

</details>

| | |
|---|---|
| **Result** | With a bounding box stored in each polygon (the `bbox` member, ᵇ in the table), ahead of or level with DuckDB (0.08 s against 0.11 s) and behind PostGIS (0.08 s against 0.06 s).  `st_dwithin` at 1 000 m: 0.03 s against 0.64 s for PostGIS. |
| **Caveat** | In these 50 000 pairs, only 20 points fall inside their polygon, so the box rules out almost every test.  DuckDB and PostGIS make the same cut by box internally.  When most points are inside the box, the box gains nothing. |
| **Without the box** | `st_intersects` takes 1.02 s on 1 thread, 0.61 s on 2 and 0.32 s on 14: 3 times DuckDB, 10 times PostGIS.  `st_dwithin`: 4.8, 3.2 and 2.0 s. |
| **Where the time goes** | The per-element cost of `map` over the positions of each ring: a test walks every edge of the polygon. |
| **For the Common uses** | Filtering pairs of a point and a polygon (stations in a park, stations outside a zone) is fast when the polygons carry their box and most points are far.  For a whole layer of points against a whole layer of polygons, use [geo_locate](super-sql/operators/geo_locate.md). |

### Neighbours and Clusters

Covers [geo_knn](super-sql/operators/geo_knn.md), [geo_dbscan](super-sql/operators/geo_dbscan.md) and the
[clusters](super-sql/operators/geo_cluster.md).

3 operations. Against PostGIS (2): 7.54 s against 5.50 s, ratio 1.37, memory 7.26.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo_knn`, 8 nearest | 20 000 × 300 000 points | 3.62 | 3.60 | 2.36 | — | 2.75 | — | 1.31 | 914 / — / 857 / 122 |
| `geo_knn_others`, 8 nearest | 300 000 points | 3.84 | 3.94 | 2.51 | — | 2.75 | — | 1.43 | 925 / — / 916 / 122 |
| `geo_dbscan`, 300 m, 5 points | 300 000 points | 3.92 | 3.76 | 2.96 | — | — | — | — | 2 209 / — / 2 201 / — |

</details>

| | |
|---|---|
| **Result** | The 8 nearest of 300 000 points for 20 000 queries: 2.4 s on 14 threads, against 2.75 s for PostGIS with its GiST index (ahead); 3.6 s on 2 threads (behind, ratio 1.3 to 1.4).  DuckDB was not compared. |
| **Not compared** | `geo_dbscan`: it measures geodesic distances, the others planar ones. |
| **Memory** | About 1 GB at the peak, against 122 MB for PostGIS. |
| **Where the time goes** | No persistent index: the candidates are built in each query, and that preparation is in the time.  PostGIS reads a GiST index built beforehand (0.9 s for all the layers, not counted).  The search gains from 14 threads, not from 2. |
| **For the Common uses** | Nearest stations, clusters of restaurants: a few seconds for hundreds of thousands of points.  Plan about 1 GB of memory. |

### Measures

Covers the [Measures](super-sql/functions/st_measures.md), [Geodesy](super-sql/functions/geo_geodesy.md),
[Sphere Distance and Closest Point](super-sql/functions/st_closest.md),
[Comparing Two Geometries](super-sql/functions/st_compare.md), [Azimuth and Projection](super-sql/functions/st_azimuth.md),
[geo_area](super-sql/operators/geo_area.md), the [geo_* distance](super-sql/operators/geo_measures.md) operators,
the [Bounding Box](super-sql/functions/st_bbox.md) and `st_x`, `st_y`, `st_npoints` of the
[Accessors](super-sql/functions/st_accessors.md).

16 operations. Against DuckDB (9): 4.38 s against 3.29 s, ratio 1.56, memory 2.90. Against PostGIS (15): 16.75 s against 6.16 s, ratio 2.38, memory 1.92.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo_area` (operator, geodesic) | 13 340 multipolygons | 1.16 | 1.00 | 1.16 | 0.83 | 0.550 | 1.40 | 1.82 | 811 / 121 / 765 / 102 |
| `st_area` | 13 340 multipolygons | 1.04 | 0.67 | 0.46 | 0.82 | 0.546 | 0.56 | 1.23 | 492 / 121 / 265 / 93 |
| `st_perimeter` | 13 340 multipolygons | 2.80 | 1.85 | 0.89 | 0.80 | 0.492 | 1.11 | 3.76 | 540 / 121 / 284 / 96 |
| `st_length` | 13 340 lines | 1.71 | 1.09 | 0.53 | 0.45 | 0.326 | 1.18 | 3.34 | 319 / 100 / 138 / 88 |
| `st_npoints`, `st_numgeometries` | 13 340 multipolygons | 0.13 | 0.10 | 0.10 | 0.06 | 0.044 | 1.67 | 2.27 | 358 / 122 / 270 / 96 |
| `st_centroid` | 13 340 multipolygons | 0.68 | 0.46 | 0.55 | 0.08 | 0.053 | 6.88 | 8.68 | 373 / 122 / 236 / 91 |
| `geo_bbox` | 13 340 multipolygons | 0.22 | 0.16 | 0.13 | 0.09 | — | 1.44 | — | 377 / 124 / 254 / — |
| `geo_point_on_surface` (operator) | 13 340 multipolygons | 0.78 | 0.54 | 0.52 | 0.09 | 0.065 | 5.78 | 8.31 | 1 062 / 145 / 1 062 / 84 |
| `st_x`, `st_y` | 1 M points | 0.04 | 0.04 | 0.04 | 0.07 | 0.147 | 0.57 | 0.27 | 27 / 144 / 27 / 32 |
| `st_distancesphere`, point × point | 1 M points | 0.17 | 0.17 | 0.17 | — | 0.197 | — | 0.86 | 39 / — / 39 / 60 |
| `st_distancesphere`, point × ring | 50 000 point × line pairs | 1.62 | 0.93 | 0.78 | — | 1.17 | — | 0.79 | 90 / — / 58 / 53 |
| `st_azimuth`, `st_project` | 1 M points | 1.24 | 0.70 | 0.25 | — | 0.377 | — | 1.86 | 130 / — / 40 / 59 |
| `st_closestpoint` | 50 000 point × line pairs | 2.26 | 1.29 | 1.01 | — | 0.834 | — | 1.55 | 99 / — / 58 / 43 |
| `st_shortestline` | 50 000 point × line pairs | 2.27 | 1.30 | 1.08 | — | 0.838 | — | 1.55 | 157 / — / 69 / 55 |
| `st_maxdistance` | 50 000 point × polygon pairs | 1.77 | 1.52 | 1.29 | — | 0.254 | — | 5.98 | 122 / — / 104 / 46 |
| `st_hausdorffdistance` | 1 334 line pairs | 5.10 | 5.09 | 5.10 | — | 0.269 | — | 18.92 | 47 / — / 47 / 39 |

</details>

| | |
|---|---|
| **Result** | Against DuckDB on 14 threads: ahead on `st_area` (0.46 s against 0.82 s) and `st_x`, `st_y`; level on `st_perimeter` and `st_length`.  Against PostGIS on 2 threads: level on `st_area` and `st_distancesphere`, ahead on the distance from a point to a ring. |
| **Behind** | `st_centroid` and `geo_point_on_surface` (6 to 9 times), `st_maxdistance` (6 times) and `st_hausdorffdistance` (19 times PostGIS). |
| **Where the time goes** | The work per position, written in SuperSQL.  The threads split the rows in chunks of 2 048: they help a layer of many rows (`st_perimeter` 2.80 s on 1 thread, 0.89 s on 14), not a few heavy rows (`st_hausdorffdistance` of 1 334 pairs: 5.1 s on 1 thread and on 14). |
| **For the Common uses** | Areas, lengths and perimeters of a whole layer of 13 340 multipolygons take under 1 s on 14 threads, as in DuckDB.  Hausdorff and maximum distances over thousands of pairs take seconds: fine for a check, slow inside a loop. |

### Transformations

Covers [Projections](super-sql/functions/st_transform.md), [Affine, Grid and Clip](super-sql/functions/st_affine.md),
[Linear Referencing](super-sql/functions/st_linear_referencing.md), [Lines](super-sql/functions/st_lines.md) and
`st_expand` of the [Bounding Box](super-sql/functions/st_bbox.md).

9 operations. Against DuckDB (6): 1.26 s against 0.87 s, ratio 1.62, memory 2.21. Against PostGIS (8): 6.85 s against 3.05 s, ratio 2.63, memory 2.26.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_transform` 4326 → 32198, points | 300 000 points | 0.07 | 0.08 | 0.07 | 0.09 | 0.067 | 0.78 | 1.19 | 38 / 104 / 38 / 94 |
| `st_transform` 4326 → 32198, polygons | 13 340 multipolygons | 0.36 | 0.31 | 0.24 | 0.40 | 0.163 | 0.60 | 1.90 | 533 / 211 / 468 / 112 |
| `st_translate` | 13 340 multipolygons | 0.32 | 0.31 | 0.29 | 0.10 | 0.060 | 2.90 | 5.17 | 614 / 189 / 420 / 103 |
| `st_rotate` | 13 340 multipolygons | 0.27 | 0.24 | 0.22 | 0.10 | 0.058 | 2.20 | 4.14 | 605 / 189 / 491 / 106 |
| `st_affine` | 13 340 multipolygons | 0.30 | 0.28 | 0.26 | 0.11 | 0.063 | 2.36 | 4.44 | 600 / 189 / 474 / 104 |
| `st_expand` | 13 340 multipolygons | 0.30 | 0.21 | 0.18 | 0.07 | — | 2.57 | — | 469 / 123 / 281 / — |
| `st_lineinterpolatepoint` | 13 340 lines | 2.86 | 1.74 | 0.96 | — | 0.842 | — | 2.07 | 232 / — / 149 / 93 |
| `st_linesubstring` | 13 340 lines | 3.04 | 1.91 | 1.25 | — | 1.16 | — | 1.65 | 284 / — / 198 / 93 |
| `st_linelocatepoint` | 50 000 point × line pairs | 2.87 | 1.98 | 1.19 | — | 0.639 | — | 3.10 | 106 / — / 73 / 54 |

</details>

| | |
|---|---|
| **Result** | `st_transform` is ahead of DuckDB (0.24 s against 0.40 s for 13 340 multipolygons).  The affine functions are 2 to 3 times DuckDB and 4 to 5 times PostGIS; linear referencing, 1.6 to 3 times PostGIS. |
| **Where the time goes** | Each function rewrites every position: the same per-element cost of `map` as the predicates, plus building the new geometry. |
| **For the Common uses** | Reprojecting a layer is as fast as in DuckDB.  Moving points along 13 340 lines takes about 1 s on 14 threads. |

### Constructors and Accessors

Covers the [Accessors](super-sql/functions/st_accessors.md), the [Constructors](super-sql/functions/st_constructors.md),
the [Editors](super-sql/functions/st_editors.md) and [Collections and Extent](super-sql/functions/st_collections.md).

14 operations. Against DuckDB (13): 2.78 s against 1.20 s, ratio 1.80, memory 0.82. Against PostGIS (14): 2.75 s against 1.36 s, ratio 2.04, memory 2.29.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_point`, `st_makepoint` (from numbers) | 1 M points | 0.04 | 0.04 | 0.04 | 0.08 | 0.245 | 0.50 | 0.16 | 30 / 274 / 30 / 37 |
| `st_makeenvelope` (from numbers) | 1 M points | 0.16 | 0.16 | 0.16 | 0.10 | 0.259 | 1.60 | 0.62 | 49 / 396 / 48 / 35 |
| `st_makeline`, point and point | 1 M points | 0.11 | 0.11 | 0.11 | 0.09 | 0.153 | 1.22 | 0.72 | 34 / 270 / 34 / 40 |
| `st_collect`, point and point | 1 M points | 0.12 | 0.12 | 0.12 | 0.09 | 0.222 | 1.33 | 0.54 | 40 / 290 / 40 / 39 |
| `st_makepolygon`, `st_polygon` | 13 340 lines | 0.22 | 0.24 | 0.27 | 0.09 | 0.062 | 3.00 | 3.87 | 397 / 175 / 388 / 79 |
| `st_collect_array` by group | 13 340 multipolygons | 0.27 | 0.27 | 0.27 | 0.15 | 0.064 | 1.80 | 4.22 | 546 / 467 / 546 / 119 |
| `st_extent` by group | 13 340 multipolygons | 0.23 | 0.23 | 0.23 | 0.07 | 0.043 | 3.29 | 5.35 | 400 / 122 / 400 / 112 |
| `st_geometryn`, `st_exteriorring`, `st_numinteriorrings` | 13 340 multipolygons | 0.13 | 0.13 | 0.13 | 0.08 | 0.048 | 1.62 | 2.71 | 270 / 171 / 242 / 90 |
| `st_pointn`, `st_startpoint`, `st_endpoint` | 13 340 lines | 0.05 | 0.05 | 0.05 | 0.06 | 0.034 | 0.83 | 1.47 | 113 / 101 / 117 / 78 |
| `st_reverse` | 13 340 multipolygons | 0.48 | 0.46 | 0.49 | 0.12 | 0.057 | 4.08 | 8.07 | 506 / 209 / 442 / 95 |
| `st_flipcoordinates`, `st_force2d` | 13 340 multipolygons | 0.70 | 0.60 | 0.63 | 0.10 | 0.060 | 6.30 | 10.00 | 573 / 198 / 435 / 105 |
| `st_multi` | 13 340 lines | 0.11 | 0.12 | 0.12 | 0.08 | 0.035 | 1.50 | 3.43 | 237 / 140 / 237 / 76 |
| `geo_to_multipolygon` | 13 340 multipolygons | 0.15 | 0.16 | 0.16 | 0.09 | 0.047 | 1.78 | 3.40 | 325 / 185 / 325 / 98 |
| `st_geometrytype`, `st_dimension`, `st_srid` | 13 340 multipolygons | 0.06 | 0.06 | 0.06 | — | 0.036 | — | 1.67 | 170 / — / 170 / 95 |

</details>

| | |
|---|---|
| **Result** | Ahead on building 1 million points from numbers (0.04 s, against 0.08 s for DuckDB and 0.25 s for PostGIS).  Behind on the functions that rewrite every position (`st_reverse`, `st_flipcoordinates`: 4 to 10 times) and on `st_extent`, `st_collect_array` by group. |
| **Where the time goes** | Small queries pay a fixed cost: each query parses the library (0.02 s for `st.spq`, 0.10 s for the whole library) and reads its input file.  DuckDB pays 0.05 s to start and load `spatial`.  In queries of 0.05 to 0.3 s, that fixed cost is a large share of the gap. |
| **For the Common uses** | Every accessor answers in a few tenths of a second on 13 340 multipolygons.  The gap rarely matters to a person; it adds up in scripts that run many small queries. |

### Overlay and Build

Covers [geo_build](super-sql/multi-step/geo_build.md) and [geo_overlay](super-sql/multi-step/geo_overlay.md).

5 operations.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo-build.sh -polygons`, round trip | 114 polygons | 1.74 | 1.79 | 1.77 | — | — | — | — | 32 / — / 33 / — |
| `geo-build.sh -polygons`, round trip | 1 334 polygons | 5.28 | 5.34 | 5.40 | — | — | — | — | 219 / — / 218 / — |
| `geo-overlay.sh` intersection | 114 polygons × 476 cells | 2.60 | 2.57 | 2.64 | — | — | — | — | 81 / — / 80 / — |
| `geo-overlay.sh` union | 114 polygons × 476 cells | 1.95 | 1.88 | 1.97 | — | — | — | — | 79 / — / 79 / — |
| `geo-overlay.sh` intersection | 1 334 polygons × 432 cells | 12.11 | 11.76 | 12.47 | — | — | — | — | 407 / — / 410 / — |

</details>

| | |
|---|---|
| **Not compared** | GEOS refuses an invalid polygon of the data (TopologyException) in DuckDB and PostGIS. |
| **Where the time goes** | These drivers run several queries in a row, each on one thread: the same time on 1, 2 and 14 threads. |
| **For the Common uses** | Overlaying the 1 334 municipalities with a grid of 432 cells: 12 s.  A layer of a hundred polygons: about 2 s. |

### Reading Formats

Covers [WKT, SVG, KML, GML, Geohash](super-sql/functions/st_formats.md) and
[WKB, Polylines, Vector Tiles](super-sql/functions/st_binary.md), on input.

5 operations. Against DuckDB (4): 11.08 s against 0.57 s, ratio 17.05, memory 2.73. Against PostGIS (5): 11.39 s against 1.22 s, ratio 17.51, memory 3.89.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_geomfromtext` | 13 340 WKT texts | 6.53 | 6.50 | 6.51 | 0.24 | 0.403 | 27.12 | 16.13 | 688 / 180 / 690 / 90 |
| `st_geomfromgeojson` | 13 340 GeoJSON texts | 2.88 | 2.87 | 2.88 | 0.22 | 0.705 | 13.09 | 4.07 | 413 / 217 / 425 / 110 |
| `st_geomfromwkb` | 500 WKB multipolygons | 0.82 | 0.83 | 0.84 | 0.05 | 0.010 | 16.80 | 83.00 | 162 / 59 / 162 / 24 |
| `st_geomfromewkb` (hexadecimal) | 500 WKB multipolygons | 0.83 | 0.83 | 0.85 | 0.06 | 0.011 | 14.17 | 75.45 | 166 / 60 / 166 / 33 |
| `st_pointfromgeohash` | 300 000 geohashes | 0.65 | 0.36 | 0.13 | — | 0.090 | — | 4.00 | 92 / — / 44 / 50 |

</details>

| | |
|---|---|
| **Result** | Behind: `st_geomfromtext` 27 times DuckDB, `st_geomfromwkb` 17 times DuckDB and 83 times PostGIS. |
| **Where the time goes** | The parser runs in SuperSQL, row by row, and gains nothing from the threads: the same time on 1, 2 and 14. |
| **For the Common uses** | A one-time cost at load: 13 340 multipolygons in WKT take 6.5 s.  Read a layer once and store it typed in BSUP (see [Queries on Typed Geometries](super-sql/typed-geometries.md)); the later queries never read the text again. |

### Writing Formats

Covers [Output as Text](super-sql/functions/st_output.md), and on output the pages of
[WKT, SVG, KML, GML, Geohash](super-sql/functions/st_formats.md) and
[WKB, Polylines, Vector Tiles](super-sql/functions/st_binary.md).

9 operations. Against DuckDB (2): 1.28 s against 0.27 s, ratio 5.15, memory 2.09. Against PostGIS (9): 10.67 s against 1.03 s, ratio 10.51, memory 4.03.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_astext` | 13 340 multipolygons | 1.02 | 0.79 | 0.48 | — | 0.119 | — | 6.64 | 480 / — / 421 / 102 |
| `st_asewkt` | 13 340 multipolygons | 1.73 | 1.27 | 0.69 | — | 0.121 | — | 10.50 | 483 / — / 417 / 100 |
| `st_asgeojson` | 13 340 multipolygons | 1.21 | 0.91 | 0.72 | 0.19 | 0.125 | 3.79 | 7.28 | 495 / 289 / 444 / 99 |
| `st_assvg` | 13 340 multipolygons | 2.07 | 1.50 | 1.06 | — | 0.213 | — | 7.04 | 562 / — / 429 / 98 |
| `st_askml` | 13 340 multipolygons | 1.87 | 1.35 | 0.89 | — | 0.132 | — | 10.23 | 530 / — / 445 / 99 |
| `st_asgml` | 13 340 multipolygons | 1.93 | 1.38 | 0.89 | — | 0.140 | — | 9.86 | 625 / — / 449 / 100 |
| `st_asbinary` | 13 340 multipolygons | 0.55 | 0.47 | 0.56 | 0.08 | 0.056 | 7.00 | 8.39 | 470 / 184 / 368 / 104 |
| `st_ashexewkb` | 13 340 multipolygons | 0.80 | 0.68 | 0.72 | — | 0.098 | — | 6.94 | 702 / — / 632 / 105 |
| `st_asencodedpolyline` | 1 334 lines | 2.33 | 2.32 | 2.34 | — | 0.031 | — | 74.84 | 64 / — / 64 / 33 |

</details>

| | |
|---|---|
| **Result** | Behind: 4 to 10 times, and 75 times for `st_asencodedpolyline`. |
| **Where the time goes** | The LZ4 compression of the BSUP output dominates the time of these queries, which write large strings or bytes. |
| **For the Common uses** | Writing a few thousand geometries as text is instant.  A whole layer of 13 340 multipolygons in GeoJSON takes 0.7 s, against 0.2 s for DuckDB. |

<a id="statistics"></a>
### Spatial Statistics

Covers every page of [Spatial Statistics](super-sql/statistiques/intro.md).  Not measured again on 2026-12-24.
Measured on 2026-12-22 with the Rust build of SuperDB, on the 1 334 municipalities and the 3 617 public schools of
Québec, against R; each measure, with its data, is in the
[benchmarks on GitHub](https://github.com/gillesclement1/superdb-spatial-extension/blob/main/BENCHMARKS.md).
DuckDB and PostGIS have no equivalent of these operators.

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

## Work in Progress

Engine changes that address the gaps above are being measured on this bench: the pull requests
[superdb/super#7876](https://github.com/superdb/super/pull/7876) and
[superdb/super#7891](https://github.com/superdb/super/pull/7891), and the directions of
[superdb/super#7879](https://github.com/superdb/super/issues/7879).  Their figures will appear here once they are
measured on a public build, with the same method and the same check of the answers.

## Method

<a id="engine"></a>
| Item | Setting |
|---|---|
| SuperDB engine | `superdb/super` at `4d8853bce`, with 20 patches: the fixes proposed in [#7876](https://github.com/superdb/super/pull/7876) and [#7891](https://github.com/superdb/super/pull/7891), and prototypes of the engine items of [#7879](https://github.com/superdb/super/issues/7879) (byte primitives, `map` and `reduce` over arrays, `values` and `where` on several threads).  Threads are set with the environment variable `SUPER_THREADS` (1, 2, or 0 for one per core). |
| Stored bounding box | `st_addbbox` on the polygons, when the layer is written; measured for the predicates only (ᵇ). |
| DuckDB | 2.0.1, official macOS arm64 CLI, `spatial` extension; default settings (14 threads, 80 % memory limit), plus `geometry_always_xy = true`. |
| PostGIS | PostgreSQL 19.0, PostGIS 3.7.0, in a Docker container limited to 14 CPUs and 6 GB; default settings (`max_parallel_workers_per_gather` 2); GiST indexes on the layers of the joins and of the nearest neighbours. |
| Rounds | 3 rounds, systems interleaved in a rotating order, median kept. |
| SuperDB time | the whole `super` process: start-up, parsing of the library, reading the BSUP input, writing the BSUP output.  For the operators that need a preparation (`geo_relate`, `geo_de9im_staged`, `geo_knn`…), the whole chain, preparation included. |
| DuckDB time | the whole CLI process, start-up and `LOAD spatial` included (0.05 s), output written to Parquet. |
| PostGIS time | the statement alone in a running server (`\timing`), connection excluded, output written with `COPY` to a binary file. |
| Memory | peak resident memory of the process (SuperDB, DuckDB); for PostGIS, the peak of the server process and its workers, sampled every 10 ms.  With the stored box, SuperDB's memory was measured on 14 threads and is used for both columns. |
| Loading | not timed: each system reads the same layers once beforehand (SuperDB: typed BSUP; DuckDB: `GEOMETRY` tables; PostGIS: `geometry(4326)` tables and `geography` copies). |
| Same answers | every output of DuckDB and PostGIS is read back and compared with SuperDB's, row by row: positions within 1e-9 degree (1e-8 for geodesic functions, 1e-6 m after `st_transform`), numbers within 1e-12 relative (1e-6 for geodesic measures), texts identical.  An operation with one differing row is not compared.  SuperDB gives the same answers on 1, 2 and 14 threads, and with and without the stored box. |

| Data | Rows |
|---|---|
| Municipalities of Québec, ten times | 13 340 multipolygons, 3.1 million positions |
| Their outer rings | 1 334 or 13 340 lines; 1 334 pairs of consecutive rings |
| Points over Québec | 1 million, 300 000, and 20 000 queries for the nearest neighbours |
| Point × polygon and point × line pairs | 50 000, each point paired with one municipality by a code |
| A second polygon layer | 1 446 multipolygons, and 31 688 multilinestrings, against the 1 334 municipalities |
| Overlay and build | 114 polygons with a grid of 476 cells; 1 334 polygons with a grid of 432 cells |
| Text and binary inputs | 13 340 WKT and GeoJSON texts; 500 WKB multipolygons; 300 000 geohashes |

<a id="update"></a>
## Keeping This Page Up to Date

When a new campaign is measured:

1. Update the table at the top: date, engine commit and patches, library commit, versions of DuckDB and PostGIS.
2. Replace the two summary tables and the folded table of each family; keep the same families and the same order.
3. Update the **Result** and **Where the time goes** rows of each family; a cause is written only when it is measured.
4. Add a line to the [log](#log).
5. Keep the anchors: the Common uses sections of the book link to `#joins-and-relations`, `#predicates`,
   `#neighbours-and-clusters`, `#measures`, `#transformations`, `#constructors-and-accessors`, `#writing-formats`
   and `#statistics`.

## Log

| Date | Change |
|---|---|
| 2026-12-25 | Page rebuilt by family, against DuckDB and PostGIS (campaign of 2026-12-24: engine `4d8853bce` + 20 patches, library `161e1d0`). |
| 2026-12-23 | Version 2.0 against 1.x, and a first comparison with DuckDB and PostGIS (engine `4d8853b`, library 2.0.0). |
| 2026-12-22 | Spatial statistics against R. |

<a id="earlier"></a>
## Earlier Measures

Single measures from earlier builds, kept for the pages that link to them.  Where they overlap the families above,
the families are current.

<a id="v2"></a>
### Version 2.0 against 1.x

On a layer stored typed, 2.0 runs at the speed of 1.x, in the same memory (over 115 operations, 0.98 of its time
and 0.99 of its memory, in geometric mean, 5 rounds each); on GeoJSON layers it takes 13 % more time and 11 % more
memory, mostly in small functions.  The method, the families, the regressions that remain and their causes are in the
[benchmarks on GitHub](https://github.com/gillesclement1/superdb-spatial-extension/blob/main/BENCHMARKS.md#extension-20-against-1x).

<a id="st_affine"></a>
### Affine, Grid and Clip

From [Affine, Grid and Clip](super-sql/functions/st_affine.md).  Current figures: [Transformations](#transformations).

On the 1 334 municipalities of Québec ten times (3.1 million positions), `st_translate`, `st_scale`, `st_rotate` and
`st_affine` took about 2.3 s, `st_snaptogrid` 5.7 s and `st_clipbybox2d` 11 s (SpatiaLite: 0.2–2.5 s).

<a id="st_closest"></a>
### Sphere Distance and Closest Point

From [Sphere Distance and Closest Point](super-sql/functions/st_closest.md).  Current figures: [Measures](#measures).

On 50 000 points, each against a municipal boundary of about 230 edges, `st_distancesphere` took 11.5 s
(SpatiaLite's planar `ST_Distance`: 0.4 s), `st_closestpoint` and `st_shortestline` 19 s (SpatiaLite's planar
functions: 2.2 s).

`st_distancesphere` of two points: 1 million pairs in 2 s, about 5× DuckDB's `ST_Distance_Sphere` once SuperDB's
start-up is taken off.

<a id="st_compare"></a>
### Comparing Two Geometries

From [Comparing Two Geometries](super-sql/functions/st_compare.md).

`geo-frechet.sh` on two lines of 700 and 650 positions: 15 s.

<a id="st_formats"></a>
### WKT, SVG, KML, GML, Geohash

From [WKT, SVG, KML, GML, Geohash](super-sql/functions/st_formats.md).  Current figures:
[Reading formats](#reading-formats) and [Writing formats](#writing-formats).

`st_geomfromtext`: 13 340 multipolygons of 3.1 million positions in 25 s (SpatiaLite's `GeomFromText`: 8.7 s);
1.6 GB of memory at the peak for those 13 340 (SpatiaLite: 61 MB), 249 MB for the 1 334 municipalities of Québec.

`st_assvg`: the absolute form, 13 340 multipolygons in 3.8 s (SpatiaLite: 0.9 s); the relative form
(`st_assvg_opts(g, 1, n)`), 9.2 s and 860 MB at the peak for the same layer (SpatiaLite: 0.9 s, 240 MB).

`st_geohash`: 1 million points in 5.4 s (SpatiaLite's `GeoHash`: 0.8 s).  `st_pointfromgeohash`: about 3.8 s for
1 million hashes of 7 characters.

<a id="st_lines"></a>
### Lines

From [Lines](super-sql/functions/st_lines.md).

`geo-subdivide.sh` on 20 random star-shaped polygons of 200 to 2 000 positions, with `M` = 64 (3 165 pieces): 25 s.

<a id="st_linear_referencing"></a>
### Linear Referencing

From [Linear Referencing](super-sql/functions/st_linear_referencing.md).  Current figures:
[Transformations](#transformations).

On 13 340 lines (the outer rings of the 1 334 municipalities of Québec, ten times), `st_lineinterpolatepoint` took
8.6 s and `st_linesubstring` 9.5 s, against 0.46 s for DuckDB to compute the geodesic lengths alone
(`ST_Length_Spheroid`) and 0.2–0.4 s for SpatiaLite's planar functions.

<a id="geo_dbscan"></a>
### geo_dbscan, geo_cluster_within

From [geo_dbscan, geo_cluster_within](super-sql/operators/geo_dbscan.md).  Current figures:
[Neighbours and clusters](#neighbours-and-clusters).

Memory: about 3 KB a point a round (1.2 GB for 15 000 restaurants at 300 m).

<a id="geo_geocode"></a>
### Geocoding

From [Geocoding](super-sql/operators/geo_geocode.md).

About 1.5 s for the 3,000 addresses of the test against the RQA.
