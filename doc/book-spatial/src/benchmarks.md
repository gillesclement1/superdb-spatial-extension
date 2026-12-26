# Benchmarks

| | |
|---|---|
| **Last updated** | 2026-12-26 (interim update: SuperDB only) |
| **Measured** | SuperDB: 2026-12-26.  DuckDB and PostGIS: 2026-12-24, **not measured again** (same machine, same data, same versions).  Statistics against R: 2026-12-22 |
| **SuperDB** | Rust engine of [superdb/super](https://github.com/superdb/super) at commit [`4d8853bce`](https://github.com/superdb/super/commit/4d8853bce), with patches 1 to 31 of the public branch [`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine), commit [`4abd2a244`](https://github.com/gillesclement1/super/commit/4abd2a244) (see [Engine](#engine)) |
| **Extension** | `main` at commit [`31a3655`](https://github.com/gillesclement1/superdb-spatial-extension/commit/31a3655) |
| **DuckDB** | 2.0.1 with the `spatial` extension, 14 threads |
| **PostgreSQL** | 19.0 with PostGIS 3.7.0 (GEOS 3.15.1, PROJ 9.9.0), at most 2 parallel workers per query |
| **Machine** | one laptop: Apple M4 Max, 14 cores, 36 GB, macOS |

This page compares the extension with DuckDB and PostGIS, family by family, on the same data and with the same
answers.  It is written for the SuperDB team, who can see where the engine spends the time, and for users, who can
see what the figures mean for the [Common uses](#impact-on-common-uses) of the book.  It is updated at the end of
each cycle of engine and library work: each update adds a line to the [log](#log) and replaces the tables.

The figures are observed, not guaranteed.  They are medians of 3 runs on one machine that was running other work at
the same time (load average 2.1 to 11.9 for SuperDB on 2026-12-26; 3.4 to 9.4 for DuckDB and PostGIS on 2026-12-24).

## Summary by Family

**Ratio** = SuperDB time ÷ the other system's time, wall clock.  Below 1, SuperDB is faster.  Each ratio is the
geometric mean over the operations of the family that both systems ran with the same answer on every row.  An
operation counts as **ahead** below 0.8, **level** from 0.8 to 1.25, and **behind** above 1.25.  The totals add the
times of those same operations.  The memory ratio is the geometric mean of the peak memory ratios.

### Against DuckDB, 14 Threads Each

| Family | Operations measured | Compared | SuperDB, 14 threads (s) | DuckDB, 14 threads (s) | Time ratio (geo. mean) | Memory ratio (geo. mean) | Ahead / level / behind |
|---|---:|---:|---:|---:|---:|---:|---|
| [Joins and relations](#joins-and-relations) | 6 | 1 | <span class="bm-ahead">3.52</span> | 12.80 | 0.27 | 4.20 | 1/0/0 |
| [Predicates](#predicates) | 7 | 6 | <span class="bm-ahead">0.41</span> | 0.61 | 0.69 | 2.42 | 5/1/0 |
| [Neighbours and clusters](#neighbours-and-clusters) | 3 | 0 | — | — | — | — | — |
| [Measures](#measures) | 18 | 9 | <span class="bm-level">4.08</span> | 3.29 | 0.95 | 2.69 | 4/2/3 |
| [Transformations](#transformations) | 14 | 6 | <span class="bm-level">0.93</span> | 0.87 | 1.11 | 2.00 | 2/1/3 |
| [Constructors and accessors](#constructors-and-accessors) | 14 | 13 | <span class="bm-level">1.51</span> | 1.20 | 1.01 | 0.95 | 5/3/5 |
| [Overlay and build](#overlay-and-build) | 9 | 0 | — | — | — | — | — |
| [Preparation and simplification](#preparation-and-simplification) | 6 | 0 | — | — | — | — | — |
| [Reading formats](#reading-formats) | 7 | 4 | <span class="bm-behind">11.09</span> | 0.57 | 16.95 | 2.79 | 0/0/4 |
| [Writing formats](#writing-formats) | 10 | 2 | <span class="bm-behind">0.96</span> | 0.27 | 3.84 | 2.23 | 0/0/2 |
| [Spatial statistics](#statistics) | 13 | 0 | — | — | — | — | — |
| **All** | 107 | 41 | <span class="bm-level">22.50</span> | 19.61 | 1.30 | 1.84 | 17/7/17 |

Colour of the SuperDB time, from the time ratio of the row: <span class="bm-ahead">faster, below 0.9</span>,
<span class="bm-level">close, 0.9 to 1.5</span>, <span class="bm-behind">slower, above 1.5</span>.

### Against PostGIS, SuperDB on 2 Threads

PostgreSQL runs a query on at most 2 parallel workers by default, so SuperDB runs on 2 threads here.

| Family | Operations measured | Compared | SuperDB, 2 threads (s) | PostGIS, ≤ 2 workers (s) | Time ratio (geo. mean) | Memory ratio (geo. mean) | Ahead / level / behind |
|---|---:|---:|---:|---:|---:|---:|---|
| [Joins and relations](#joins-and-relations) | 6 | 2 | <span class="bm-ahead">8.15</span> | 62.20 | 0.18 | 6.13 | 2/0/0 |
| [Predicates](#predicates) | 7 | 7 | <span class="bm-level">1.34</span> | 0.96 | 1.43 | 3.27 | 0/0/7 |
| [Neighbours and clusters](#neighbours-and-clusters) | 3 | 2 | <span class="bm-level">8.16</span> | 5.50 | 1.48 | 7.64 | 0/0/2 |
| [Measures](#measures) | 18 | 15 | <span class="bm-level">6.10</span> | 6.16 | 0.96 | 2.27 | 6/4/5 |
| [Transformations](#transformations) | 14 | 8 | <span class="bm-level">2.42</span> | 3.05 | 1.27 | 2.42 | 4/0/4 |
| [Constructors and accessors](#constructors-and-accessors) | 14 | 14 | <span class="bm-level">1.56</span> | 1.36 | 1.20 | 2.32 | 4/2/8 |
| [Overlay and build](#overlay-and-build) | 9 | 0 | — | — | — | — | — |
| [Preparation and simplification](#preparation-and-simplification) | 6 | 0 | — | — | — | — | — |
| [Reading formats](#reading-formats) | 7 | 5 | <span class="bm-behind">11.38</span> | 1.22 | 17.09 | 3.97 | 0/0/5 |
| [Writing formats](#writing-formats) | 10 | 9 | <span class="bm-behind">9.58</span> | 1.03 | 9.67 | 4.10 | 0/0/9 |
| [Spatial statistics](#statistics) | 13 | 0 | — | — | — | — | — |
| **All** | 107 | 62 | <span class="bm-behind">48.69</span> | 81.50 | 1.86 | 2.93 | 16/6/40 |

In short:

| Where SuperDB stands | Families |
|---|---|
| Ahead of both | [Joins and relations](#joins-and-relations): 2.6 to 12 times faster |
| Ahead of DuckDB, close to PostGIS | [Predicates](#predicates): ratio 0.69 against DuckDB, 1.43 against PostGIS |
| Level with both | [Measures](#measures): ratio 0.95 against DuckDB, 0.96 against PostGIS; ahead on areas, lengths and distances |
| Close (ratio 0.9 to 1.5) | [Transformations](#transformations), [Constructors and accessors](#constructors-and-accessors), [Neighbours and clusters](#neighbours-and-clusters) against PostGIS (a setback, see the family) |
| Far behind | [Reading formats](#reading-formats) (17 times) and [Writing formats](#writing-formats) (4 to 10 times) |
| Not compared | [Overlay and build](#overlay-and-build), [Preparation and simplification](#preparation-and-simplification): the others refuse invalid input or use another algorithm; [Spatial statistics](#statistics): compared with R |
| Memory | SuperDB uses more memory in most operations: 1.8 times DuckDB's and 2.9 times PostGIS's, in geometric mean |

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

6 operations. Against DuckDB (1): 3.52 s against 12.80 s, ratio 0.27, memory 4.20. Against PostGIS (2): 8.15 s against 62.20 s, ratio 0.18, memory 6.13.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo_locate` (point in polygon) | 1 M points × 1 334 polygons | 8.10 | 8.08 | 8.06 | — | — | — | — | 1 630 / — / 1 668 / — |
| `geo_relate` (intersects, within) | 1 446 × 1 334 polygons | 3.52 | 3.75 | 3.52 | 12.80 | 9.80 | 0.27 | 0.38 | 1 386 / 330 / 1 302 / 264 |
| `geo_de9im_staged` (matrices) | 1 446 × 1 334 polygons | 3.97 | 4.40 | 4.22 | — | 52.40 | — | 0.08 | 1 653 / — / 1 541 / 202 |
| `geo_intersection_area` | 1 446 × 1 334 polygons | 9.07 | 9.17 | 9.55 | — | — | — | — | 1 653 / — / 1 541 / — |
| `geo_area_shares` | 1 446 × 1 334 polygons | 9.06 | 9.17 | 9.53 | — | — | — | — | 1 653 / — / 1 541 / — |
| `geo_length_in` | 31 688 lines × 1 334 polygons | 6.45 | 6.70 | 6.56 | — | — | — | — | 1 653 / — / 1 541 / — |

</details>

| | |
|---|---|
| **Result** | Ahead of both.  `geo_relate` of 1 446 polygons against 1 334: 3.5 s, against 12.8 s for DuckDB and 9.8 s for PostGIS.  The DE-9IM matrices of the same pairs: 4.4 s on 2 threads, against 52.4 s for PostGIS `ST_Relate`. |
| **Memory** | 1.3 to 1.7 GB at the peak, against 0.2 to 0.3 GB. |
| **Not compared** | `geo_locate` (0.5 % of points placed otherwise on a boundary), `geo_intersection_area` and `geo_area_shares` (GEOS refuses an invalid polygon of the data in both systems), `geo_length_in` (10 lengths of 34 508 differ). |
| **Where the time goes** | A net advantage of SuperDB: the operators work on the tables of edges and bands that [geo_prepare](super-sql/operators/geo_prepare.md) stores in the database.  The times include that preparation.  These operators stay on one thread: about the same time on 1, 2 and 14. |
| **For the Common uses** | Relating two whole layers (which parks cross a county limit, which zones share a border, the area of each zone in each municipality) is where the extension is fastest.  Plan about 2 GB of memory for layers of a few thousand polygons. |

### Predicates

Covers the [Predicates](super-sql/functions/st_predicates.md) (`st_intersects`, `st_contains`, `st_within`,
`st_covers`, `st_disjoint`…), [st_dwithin](super-sql/functions/st_measures.md#st_dwithin), and `st_isclosed`,
`st_isempty` of the [Accessors](super-sql/functions/st_accessors.md).

7 operations. Against DuckDB (6): 0.41 s against 0.61 s, ratio 0.69, memory 2.42. Against PostGIS (7): 1.34 s against 0.96 s, ratio 1.43, memory 3.27.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_intersects`, point × polygon | 50 000 point × polygon pairs | 0.12 | 0.08 | 0.07 | 0.11 | 0.059 | 0.64 | 1.36 | 208 / 74 / 170 / 47 |
| `st_contains`, point × polygon | 50 000 point × polygon pairs | 0.12 | 0.08 | 0.07 | 0.11 | 0.061 | 0.64 | 1.31 | 211 / 75 / 164 / 48 |
| `st_within`, point × polygon | 50 000 point × polygon pairs | 0.12 | 0.08 | 0.07 | 0.11 | 0.060 | 0.64 | 1.33 | 211 / 74 / 165 / 53 |
| `st_covers`, point × polygon | 50 000 point × polygon pairs | 0.12 | 0.08 | 0.07 | 0.11 | 0.059 | 0.64 | 1.36 | 211 / 74 / 161 / 46 |
| `st_disjoint`, point × polygon | 50 000 point × polygon pairs | 0.12 | 0.08 | 0.07 | 0.11 | 0.059 | 0.64 | 1.36 | 214 / 75 / 168 / 46 |
| `st_dwithin`, point × polygon, 1 000 m | 50 000 point × polygon pairs | 1.18 | 0.89 | 0.56 | — | 0.639 | — | 1.39 | 327 / — / 204 / 52 |
| `st_isclosed`, `st_isempty` | 13 340 lines | 0.06 | 0.05 | 0.06 | 0.06 | 0.025 | 1.00 | 2.00 | 109 / 99 / 107 / 52 |

</details>

| | |
|---|---|
| **Result** | The 50 000 point × polygon pairs take 0.12 s on 1 thread, 0.08 s on 2 and 0.07 s on 14, without any stored bounding box: ahead of DuckDB (0.11 s), 1.3 to 1.4 times PostGIS (0.06 s).  On 2026-12-24 they took 1.02 s on 1 thread without a box.  `st_dwithin` at 1 000 m: 0.56 s on 14 threads, 0.89 s on 2, against 0.64 s for PostGIS. |
| **Where the time goes** | The library prepares each polygon once (a function of one argument, which the engine evaluates once per distinct value, patch 24): its edges are listed under the bands of rows they meet, and a point tests only the edges of its band, found by binary search (`search_sorted`, patch 25).  Since patch 31, the engine prepares the polygons on several threads, so the predicates gain from the threads again. |
| <a id="bbox"></a>**Stored box** | Not used in this campaign.  On 2026-12-24, with the box stored by [st_addbbox](super-sql/functions/st_bbox.md#the-stored-bounding-box), the same pairs took 0.08 s: the box answers a point outside it without walking the rings, and gains nothing for a point inside (here, 20 points of 50 000 are inside their polygon). |
| **For the Common uses** | Filtering pairs of a point and a polygon (stations in a park, stations outside a zone) is as fast as in DuckDB, whether the points are inside or outside.  For a whole layer of points against a whole layer of polygons, use [geo_locate](super-sql/operators/geo_locate.md). |

### Neighbours and Clusters

Covers [geo_knn](super-sql/operators/geo_knn.md), [geo_dbscan](super-sql/operators/geo_dbscan.md) and the
[clusters](super-sql/operators/geo_cluster.md).

3 operations. Against PostGIS (2): 8.16 s against 5.50 s, ratio 1.48, memory 7.64.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo_knn`, 8 nearest | 20 000 × 300 000 points | 3.56 | 3.86 | 3.05 | — | 2.75 | — | 1.40 | 847 / — / 946 / 122 |
| `geo_knn_others`, 8 nearest | 300 000 points | 4.08 | 4.30 | 3.50 | — | 2.75 | — | 1.56 | 860 / — / 918 / 122 |
| `geo_dbscan`, 300 m, 5 points | 300 000 points | 3.62 | 3.43 | 2.85 | — | — | — | — | 2 181 / — / 2 159 / — |

</details>

| | |
|---|---|
| **Result** | The 8 nearest of 300 000 points for 20 000 queries: 3.1 s on 14 threads and 3.9 s on 2, against 2.75 s for PostGIS with its GiST index (ratio 1.40; 1.56 for `geo_knn_others`).  DuckDB was not compared. |
| **Setback** | On 2026-12-25 the same query took 2.0 s on 14 threads and 2.7 s on 2.  The setback comes from patch 29, which gives the values of `unnest` a slice of rows at a time, cut too fine for these queries.  Patch 32, pushed after this campaign, slices only long outputs: in a separate measure, it brings `geo_knn` on 2 threads from 3.42 s to 2.32 s.  The next update will measure it here. |
| **Not compared** | `geo_dbscan`: it measures geodesic distances, the others planar ones. |
| **Memory** | About 0.9 GB at the peak, against 122 MB for PostGIS; 2.2 GB for `geo_dbscan`. |
| **Where the time goes** | No persistent index: the candidates are built in each query, and that preparation is in the time.  PostGIS reads a GiST index built beforehand (0.9 s for all the layers, not counted). |
| **For the Common uses** | Nearest stations, clusters of restaurants: 3 to 4 s for hundreds of thousands of points.  Plan 1 to 2 GB of memory. |

### Measures

Covers the [Measures](super-sql/functions/st_measures.md), [Geodesy](super-sql/functions/geo_geodesy.md),
[Sphere Distance and Closest Point](super-sql/functions/st_closest.md),
[Comparing Two Geometries](super-sql/functions/st_compare.md), [Azimuth and Projection](super-sql/functions/st_azimuth.md),
[geo_area](super-sql/operators/geo_area.md), the [geo_* distance](super-sql/operators/geo_measures.md) operators,
the [Bounding Box](super-sql/functions/st_bbox.md) and `st_x`, `st_y`, `st_npoints` of the
[Accessors](super-sql/functions/st_accessors.md).

18 operations. Against DuckDB (9): 4.08 s against 3.29 s, ratio 0.95, memory 2.69. Against PostGIS (15): 6.10 s against 6.16 s, ratio 0.96, memory 2.27.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo_area` (operator, geodesic) | 13 340 multipolygons | 1.19 | 1.21 | 2.45 | 0.83 | 0.550 | 2.95 | 2.20 | 577 / 121 / 401 / 102 |
| `st_area` | 13 340 multipolygons | 0.94 | 0.60 | 0.35 | 0.82 | 0.546 | 0.43 | 1.10 | 484 / 121 / 244 / 93 |
| `st_perimeter` | 13 340 multipolygons | 1.25 | 0.78 | 0.30 | 0.80 | 0.492 | 0.37 | 1.59 | 579 / 121 / 263 / 96 |
| `st_length` | 13 340 lines | 0.80 | 0.52 | 0.27 | 0.45 | 0.326 | 0.60 | 1.60 | 473 / 100 / 165 / 88 |
| `st_npoints`, `st_numgeometries` | 13 340 multipolygons | 0.05 | 0.05 | 0.05 | 0.06 | 0.044 | 0.83 | 1.14 | 180 / 122 / 180 / 96 |
| `st_centroid` | 13 340 multipolygons | 0.23 | 0.16 | 0.11 | 0.08 | 0.053 | 1.38 | 3.02 | 389 / 122 / 223 / 91 |
| `st_envelope`, `st_xmin`, `st_ymax` | 13 340 multipolygons | 0.34 | 0.26 | 0.17 | — | — | — | — | 534 / — / 249 / — |
| `geo_bbox` | 13 340 multipolygons | 0.16 | 0.12 | 0.08 | 0.09 | — | 0.89 | — | 297 / 124 / 183 / — |
| `geo_point_on_surface` (operator) | 13 340 multipolygons | 0.75 | 0.59 | 0.44 | 0.09 | 0.065 | 4.89 | 9.08 | 873 / 145 / 795 / 84 |
| `st_x`, `st_y` | 1 M points | 0.03 | 0.03 | 0.03 | 0.07 | 0.147 | 0.43 | 0.20 | 36 / 144 / 27 / 32 |
| `st_distance`, point × polygon | 50 000 point × polygon pairs | 1.17 | 0.88 | 0.56 | — | — | — | — | 323 / — / 210 / — |
| `st_distancesphere`, point × point | 1 M points | 0.16 | 0.17 | 0.16 | — | 0.197 | — | 0.86 | 36 / — / 31 / 60 |
| `st_distancesphere`, point × ring | 50 000 point × line pairs | 0.51 | 0.29 | 0.24 | — | 1.17 | — | 0.25 | 255 / — / 109 / 53 |
| `st_azimuth`, `st_project` | 1 M points | 0.72 | 0.44 | 0.15 | — | 0.377 | — | 1.17 | 172 / — / 62 / 59 |
| `st_closestpoint` | 50 000 point × line pairs | 0.86 | 0.50 | 0.48 | — | 0.834 | — | 0.60 | 343 / — / 171 / 43 |
| `st_shortestline` | 50 000 point × line pairs | 0.88 | 0.52 | 0.61 | — | 0.838 | — | 0.62 | 416 / — / 176 / 55 |
| `st_maxdistance` | 50 000 point × polygon pairs | 0.07 | 0.06 | 0.05 | — | 0.254 | — | 0.24 | 121 / — / 99 / 46 |
| `st_hausdorffdistance` | 1 334 line pairs | 0.19 | 0.18 | 0.20 | — | 0.269 | — | 0.67 | 178 / — / 139 / 39 |

</details>

| | |
|---|---|
| **Result** | Against DuckDB on 14 threads: ahead on `st_area` (0.35 s against 0.82 s), `st_perimeter` (0.30 s against 0.80 s), `st_length` and `st_x`, `st_y`.  Against PostGIS on 2 threads: ahead on the distances (`st_closestpoint`, `st_shortestline`, `st_distancesphere`, `st_maxdistance`, `st_hausdorffdistance`), level on `st_area`, `st_npoints` and `st_azimuth`. |
| **Behind** | `geo_point_on_surface` (5 to 9 times), `st_centroid` (1.4 times DuckDB, 3 times PostGIS), the `geo_area` operator (2.45 s on 14 threads in this run, 1.2 s on 1 and 2), and `st_perimeter`, `st_length` against PostGIS on 2 threads (1.6 times). |
| **Projected coordinates** | New: a geometry with a coordinate beyond 360 is now measured in the plane, in the units of its coordinates, as PostGIS on `geometry` (see [Changes](changes.md#2026-12-25-stored-bounding-box-threads-generic-array-primitives-needs-the-experimental-engine)).  The layers of this bench are in longitude and latitude: their answers do not change. |
| **Where the time goes** | The work per position, written in SuperSQL.  The threads help a layer of many rows (`st_perimeter` 1.25 s on 1 thread, 0.30 s on 14).  `st_hausdorffdistance` of 1 334 pairs now takes 0.20 s (5.1 s on 2026-12-24). |
| **For the Common uses** | Areas, lengths and perimeters of a whole layer of 13 340 multipolygons take 0.3 s on 14 threads, faster than DuckDB.  Distances between a point and a ring, closest points and Hausdorff distances are faster than PostGIS. |

### Transformations

Covers [Projections](super-sql/functions/st_transform.md), [Affine, Grid and Clip](super-sql/functions/st_affine.md),
[Linear Referencing](super-sql/functions/st_linear_referencing.md), [Lines](super-sql/functions/st_lines.md),
[Hulls and Enclosing Shapes](super-sql/functions/st_hulls.md) and `st_expand` of the
[Bounding Box](super-sql/functions/st_bbox.md).

14 operations. Against DuckDB (6): 0.93 s against 0.87 s, ratio 1.11, memory 2.00. Against PostGIS (8): 2.42 s against 3.05 s, ratio 1.27, memory 2.42.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_transform` 4326 → 32198, points | 300 000 points | 0.04 | 0.04 | 0.04 | 0.09 | 0.067 | 0.44 | 0.60 | 39 / 104 / 31 / 94 |
| `st_transform` 4326 → 32198, polygons | 13 340 multipolygons | 0.33 | 0.27 | 0.21 | 0.40 | 0.163 | 0.52 | 1.66 | 516 / 211 / 440 / 112 |
| `st_translate` | 13 340 multipolygons | 0.25 | 0.23 | 0.23 | 0.10 | 0.060 | 2.30 | 3.83 | 536 / 189 / 397 / 103 |
| `st_rotate` | 13 340 multipolygons | 0.18 | 0.17 | 0.16 | 0.10 | 0.058 | 1.60 | 2.93 | 541 / 189 / 428 / 106 |
| `st_affine` | 13 340 multipolygons | 0.23 | 0.22 | 0.21 | 0.11 | 0.063 | 1.91 | 3.49 | 535 / 189 / 435 / 104 |
| `st_snaptogrid` 0.001 | 13 340 multipolygons | 1.09 | 0.82 | 0.70 | — | — | — | — | 610 / — / 394 / — |
| `st_expand` | 13 340 multipolygons | 0.13 | 0.11 | 0.08 | 0.07 | — | 1.14 | — | 371 / 123 / 237 / — |
| `st_clipbybox2d` | 13 340 multipolygons | 2.54 | 1.61 | 1.48 | — | — | — | — | 475 / — / 280 / — |
| `st_segmentize` 500 m | 1 334 multipolygons | 1.04 | 1.04 | 1.04 | — | — | — | — | 140 / — / 136 / — |
| `st_lineinterpolatepoint` | 13 340 lines | 0.83 | 0.54 | 0.28 | — | 0.842 | — | 0.64 | 491 / — / 186 / 93 |
| `st_linesubstring` | 13 340 lines | 0.91 | 0.62 | 0.34 | — | 1.16 | — | 0.54 | 503 / — / 228 / 93 |
| `st_linelocatepoint` | 50 000 point × line pairs | 0.44 | 0.33 | 0.29 | — | 0.639 | — | 0.52 | 208 / — / 152 / 54 |
| `st_convexhull` | 1 334 multipolygons | 5.61 | 3.64 | 4.20 | — | — | — | — | 733 / — / 685 / — |
| `st_orientedenvelope`, `st_minimumboundingcircle` | 1 334 multipolygons | 11.96 | 7.44 | 8.61 | — | — | — | — | 923 / — / 799 / — |

</details>

| | |
|---|---|
| **Result** | `st_transform` is ahead of DuckDB (0.21 s against 0.40 s for 13 340 multipolygons).  Linear referencing is ahead of PostGIS (0.52 to 0.64 of its time).  The affine functions are 1.6 to 2.3 times DuckDB and 3 to 4 times PostGIS. |
| **Not compared** | `st_snaptogrid`, `st_clipbybox2d`, `st_segmentize`, and the hulls (`st_convexhull` 5.6 s on 1 thread and 3.6 s on 2, `st_orientedenvelope` 12 s and 7.4 s, on the 1 334 municipalities). |
| **Where the time goes** | Writing the BSUP output takes a large share of the time (below).  The BSUP writer is an engine item (see [Work in Progress](#work-in-progress)). |
| **Share of BSUP writing** | Copying the output of the query alone (reading it, writing it as BSUP, starting the process) takes 29 to 60 % of the time of `st_translate`, `st_rotate` and `st_affine` on 14 threads, 22 % for `st_transform`, 8 % for `st_expand`, which writes little.  An upper bound: the copy includes reading and the start of the process. |
| **For the Common uses** | Reprojecting a layer is faster than in DuckDB.  Moving points along 13 340 lines takes 0.3 s on 14 threads. |

### Constructors and Accessors

Covers the [Accessors](super-sql/functions/st_accessors.md), the [Constructors](super-sql/functions/st_constructors.md),
the [Editors](super-sql/functions/st_editors.md) and [Collections and Extent](super-sql/functions/st_collections.md).

14 operations. Against DuckDB (13): 1.51 s against 1.20 s, ratio 1.01, memory 0.95. Against PostGIS (14): 1.56 s against 1.36 s, ratio 1.20, memory 2.32.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_point`, `st_makepoint` (from numbers) | 1 M points | 0.03 | 0.02 | 0.02 | 0.08 | 0.245 | 0.25 | 0.08 | 58 / 274 / 33 / 37 |
| `st_makeenvelope` (from numbers) | 1 M points | 0.15 | 0.08 | 0.06 | 0.10 | 0.259 | 0.60 | 0.31 | 98 / 396 / 74 / 35 |
| `st_makeline`, point and point | 1 M points | 0.09 | 0.05 | 0.05 | 0.09 | 0.153 | 0.56 | 0.33 | 64 / 270 / 43 / 40 |
| `st_collect`, point and point | 1 M points | 0.10 | 0.06 | 0.05 | 0.09 | 0.222 | 0.56 | 0.27 | 63 / 290 / 44 / 39 |
| `st_makepolygon`, `st_polygon` | 13 340 lines | 0.20 | 0.19 | 0.21 | 0.09 | 0.062 | 2.33 | 3.06 | 397 / 175 / 380 / 79 |
| `st_collect_array` by group | 13 340 multipolygons | 0.24 | 0.24 | 0.25 | 0.15 | 0.064 | 1.67 | 3.75 | 648 / 467 / 551 / 119 |
| `st_extent` by group | 13 340 multipolygons | 0.19 | 0.14 | 0.12 | 0.07 | 0.043 | 1.71 | 3.26 | 418 / 122 / 389 / 112 |
| `st_geometryn`, `st_exteriorring`, `st_numinteriorrings` | 13 340 multipolygons | 0.12 | 0.10 | 0.10 | 0.08 | 0.048 | 1.25 | 2.08 | 230 / 171 / 238 / 90 |
| `st_pointn`, `st_startpoint`, `st_endpoint` | 13 340 lines | 0.03 | 0.03 | 0.03 | 0.06 | 0.034 | 0.50 | 0.88 | 109 / 101 / 109 / 78 |
| `st_reverse` | 13 340 multipolygons | 0.16 | 0.15 | 0.15 | 0.12 | 0.057 | 1.25 | 2.63 | 383 / 209 / 354 / 95 |
| `st_flipcoordinates`, `st_force2d` | 13 340 multipolygons | 0.26 | 0.23 | 0.23 | 0.10 | 0.060 | 2.30 | 3.83 | 582 / 198 / 424 / 105 |
| `st_multi` | 13 340 lines | 0.10 | 0.09 | 0.10 | 0.08 | 0.035 | 1.25 | 2.57 | 214 / 140 / 225 / 76 |
| `geo_to_multipolygon` | 13 340 multipolygons | 0.16 | 0.14 | 0.14 | 0.09 | 0.047 | 1.56 | 2.98 | 289 / 185 / 289 / 98 |
| `st_geometrytype`, `st_dimension`, `st_srid` | 13 340 multipolygons | 0.04 | 0.04 | 0.04 | — | 0.036 | — | 1.11 | 149 / — / 147 / 95 |

</details>

| | |
|---|---|
| **Result** | Ahead of both on building geometries from numbers (1 million points in 0.02 s, against 0.08 s for DuckDB and 0.25 s for PostGIS; envelopes, lines, collections of two points), and on `st_pointn` against DuckDB.  Behind on the functions that write a new geometry of every row (`st_flipcoordinates`, `st_makepolygon`: 2 to 4 times) and on `st_extent`, `st_collect_array` by group. |
| **Where the time goes** | Mostly writing the BSUP output.  Parsing the library is no longer a fixed cost that counts: 0.01 s for `st.spq`, 0.03 s for the whole library (unused declarations are pruned, see [Engine](#engine)); DuckDB pays 0.05 s to start and load `spatial`. |
| **Share of BSUP writing** | Copying the output of the query alone takes 65 to 92 % of the time of the functions that write geometries (21 to 41 MB of output: `st_reverse`, `st_flipcoordinates`, `st_makepolygon`, `st_multi`…) on 14 threads, and 5 to 12 % of those that write little (`st_extent`, `st_geometrytype`).  An upper bound: the copy includes reading and the start of the process. |
| **For the Common uses** | Every accessor answers in under 0.3 s on 13 340 multipolygons.  The gap rarely matters to a person; it adds up in scripts that run many small queries. |

### Overlay and Build

Covers [geo_build](super-sql/multi-step/geo_build.md), [geo_overlay](super-sql/multi-step/geo_overlay.md),
[geo_buffer](super-sql/multi-step/geo_buffer.md), [geo_makevalid](super-sql/multi-step/geo_makevalid.md),
[geo_concavehull](super-sql/multi-step/geo_concavehull.md) and `geo-subdivide.sh` of [Lines](super-sql/functions/st_lines.md).

9 operations.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo-build.sh -polygons`, round trip | 114 polygons | 1.44 | 1.43 | 1.43 | — | — | — | — | 32 / — / 32 / — |
| `geo-build.sh -polygons`, round trip | 1 334 polygons | 5.15 | 4.99 | 4.97 | — | — | — | — | 221 / — / 224 / — |
| `geo-overlay.sh` intersection | 114 polygons × 476 cells | 2.04 | 2.06 | 2.04 | — | — | — | — | 75 / — / 74 / — |
| `geo-overlay.sh` union | 114 polygons × 476 cells | 1.41 | 1.40 | 1.44 | — | — | — | — | 79 / — / 75 / — |
| `geo-overlay.sh` intersection | 1 334 polygons × 432 cells | 11.71 | 11.21 | 11.37 | — | — | — | — | 402 / — / 400 / — |
| `geo-buffer.sh` 200 m | 114 polygons | 2.94 | 2.94 | 3.08 | — | — | — | — | 166 / — / 167 / — |
| `geo-makevalid.sh` | 114 polygons | 1.93 | 1.92 | 1.95 | — | — | — | — | 63 / — / 63 / — |
| `geo-subdivide.sh` 64 | 114 polygons | 10.34 | 10.45 | 10.49 | — | — | — | — | 69 / — / 69 / — |
| `geo-concavehull.sh` 0.3 | 114 polygons | 18.48 | 16.58 | 16.17 | — | — | — | — | 206 / — / 182 / — |

</details>

| | |
|---|---|
| **Not compared** | GEOS refuses an invalid polygon of the data (TopologyException) in DuckDB and PostGIS, or uses another algorithm (buffer, repair, subdivision, concave hull). |
| **Where the time goes** | These drivers run several queries in a row, each on one thread: the same time on 1, 2 and 14 threads. |
| **For the Common uses** | Overlaying the 1 334 municipalities with a grid of 432 cells: 12 s.  A layer of a hundred polygons: 1.5 to 3 s for an overlay, a buffer or a repair; 10 s for a subdivision and 17 s for a concave hull. |

### Preparation and Simplification

Covers [geo_validate](super-sql/operators/geo_validate.md) (with `geo_prepare_valid` and `geo_valid_pairs`) and
[geo_simplify](super-sql/operators/geo_simplify.md) (the simplification of a coverage).

6 operations.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo_prepare_valid`, `geo_valid_pairs` | 1 334 multipolygons | 8.68 | 8.84 | 8.70 | — | — | — | — | 1 962 / — / 1 926 / — |
| `geo_validate` | 1 334 multipolygons | 0.33 | 0.33 | 0.33 | — | — | — | — | 304 / — / 300 / — |
| `geo_prepare_valid`, `geo_valid_pairs` | 1 446 multipolygons | 9.87 | 9.79 | 9.64 | — | — | — | — | 1 310 / — / 1 304 / — |
| `geo_validate` | 1 446 multipolygons | 0.28 | 0.27 | 0.27 | — | — | — | — | 241 / — / 243 / — |
| coverage simplification (`dp-poly.sh`), 0.001° | 114 polygons | 1.36 | 1.36 | 1.37 | — | — | — | — | 41 / — / 41 / — |
| coverage simplification (`dp-poly.sh`), 0.001° | 1 334 multipolygons | 4.92 | 4.72 | 4.80 | — | — | — | — | 169 / — / 168 / — |

</details>

| | |
|---|---|
| **Not compared** | `geo_validate` has another definition of validity than `ST_IsValid`; the coverage simplification uses another algorithm than theirs. |
| **Where the time goes** | The preparation (`geo_prepare_valid`, `geo_valid_pairs`) holds most of the time and stays on one thread; the check itself is 0.3 to 0.4 s. |
| **For the Common uses** | Checking the 1 334 municipalities: 9 s and 2 GB of memory at the peak, once per layer.  Simplifying them as a coverage: 5 s. |

### Reading Formats

Covers [WKT, SVG, KML, GML, Geohash](super-sql/functions/st_formats.md),
[WKB, Polylines, Vector Tiles](super-sql/functions/st_binary.md) and
[geo_geoarrow_rows](super-sql/operators/geo_geoarrow.md), on input.

7 operations. Against DuckDB (4): 11.09 s against 0.57 s, ratio 16.95, memory 2.79. Against PostGIS (5): 11.38 s against 1.22 s, ratio 17.09, memory 3.97.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_geomfromtext` | 13 340 WKT texts | 6.54 | 6.53 | 6.52 | 0.24 | 0.403 | 27.17 | 16.20 | 703 / 180 / 703 / 90 |
| `st_geomfromgeojson` | 13 340 GeoJSON texts | 2.90 | 2.90 | 2.91 | 0.22 | 0.705 | 13.23 | 4.11 | 435 / 217 / 435 / 110 |
| `st_geomfromwkb` | 500 WKB multipolygons | 0.80 | 0.81 | 0.81 | 0.05 | 0.010 | 16.20 | 81.00 | 164 / 59 / 164 / 24 |
| `st_geomfromewkb` (hexadecimal) | 500 WKB multipolygons | 0.82 | 0.81 | 0.85 | 0.06 | 0.011 | 14.17 | 73.64 | 167 / 60 / 167 / 33 |
| `st_linefromencodedpolyline` | 13 340 encoded polylines | 16.33 | 11.03 | 14.44 | — | — | — | — | 772 / — / 340 / — |
| `st_pointfromgeohash` | 300 000 geohashes | 0.63 | 0.33 | 0.09 | — | 0.090 | — | 3.67 | 102 / — / 46 / 50 |
| `geo_geoarrow_rows` (GeoParquet) | 13 340 multipolygons (GeoParquet) | 0.83 | 0.64 | 0.54 | — | — | — | — | 569 / — / 419 / — |

</details>

| | |
|---|---|
| **Result** | Behind: `st_geomfromtext` 27 times DuckDB, `st_geomfromwkb` 16 times DuckDB and 81 times PostGIS.  `st_linefromencodedpolyline`: 16 s for 13 340 lines on 1 thread, 11 s on 2, 14 s on 14. |
| **Where the time goes** | The parser runs in SuperSQL, row by row, and gains nothing from the threads: the same time on 1, 2 and 14, except for the encoded polylines and geohashes. |
| **For the Common uses** | A one-time cost at load: 13 340 multipolygons in WKT take 6.5 s; in GeoParquet, with [geo_geoarrow_rows](super-sql/operators/geo_geoarrow.md), 0.5 s.  Read a layer once and store it typed in BSUP (see [Queries on Typed Geometries](super-sql/typed-geometries.md)); the later queries never read the text again. |

### Writing Formats

Covers [Output as Text](super-sql/functions/st_output.md), and on output the pages of
[WKT, SVG, KML, GML, Geohash](super-sql/functions/st_formats.md) and
[WKB, Polylines, Vector Tiles](super-sql/functions/st_binary.md).

10 operations. Against DuckDB (2): 0.96 s against 0.27 s, ratio 3.84, memory 2.23. Against PostGIS (9): 9.58 s against 1.03 s, ratio 9.67, memory 4.10.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_astext` | 13 340 multipolygons | 1.03 | 0.77 | 0.45 | — | 0.119 | — | 6.47 | 473 / — / 403 / 102 |
| `st_asewkt` | 13 340 multipolygons | 1.74 | 1.23 | 0.65 | — | 0.121 | — | 10.17 | 484 / — / 422 / 100 |
| `st_asgeojson` | 13 340 multipolygons | 1.22 | 0.90 | 0.56 | 0.19 | 0.125 | 2.95 | 7.20 | 511 / 289 / 441 / 99 |
| `st_assvg` | 13 340 multipolygons | 2.07 | 1.47 | 0.94 | — | 0.213 | — | 6.90 | 541 / — / 438 / 98 |
| `st_askml` | 13 340 multipolygons | 1.89 | 1.33 | 0.75 | — | 0.132 | — | 10.08 | 540 / — / 440 / 99 |
| `st_asgml` | 13 340 multipolygons | 1.92 | 1.35 | 0.76 | — | 0.140 | — | 9.64 | 625 / — / 469 / 100 |
| `st_asbinary` | 13 340 multipolygons | 0.56 | 0.43 | 0.40 | 0.08 | 0.056 | 5.00 | 7.68 | 519 / 184 / 429 / 104 |
| `st_ashexewkb` | 13 340 multipolygons | 0.79 | 0.62 | 0.53 | — | 0.098 | — | 6.33 | 722 / — / 669 / 105 |
| `st_asencodedpolyline` | 1 334 lines | 2.31 | 1.48 | 1.68 | — | 0.031 | — | 47.74 | 72 / — / 60 / 33 |
| `st_geohash` | 300 000 points | 0.62 | 0.34 | 0.10 | — | — | — | — | 108 / — / 54 / — |

</details>

| | |
|---|---|
| **Result** | Behind: 3 to 10 times, and 48 times for `st_asencodedpolyline` (75 on 2026-12-25). |
| **Where the time goes** | The LZ4 compression of the BSUP output dominates the time of these queries, which write large strings or bytes. |
| **For the Common uses** | Writing a few thousand geometries as text is instant.  A whole layer of 13 340 multipolygons in GeoJSON takes 0.6 s, against 0.2 s for DuckDB. |

<a id="statistics"></a>
### Spatial Statistics

Covers every page of [Spatial Statistics](super-sql/statistiques/intro.md).  DuckDB and PostGIS have no equivalent of
these operators.  The SuperDB times of 13 operators, measured on 2026-12-26 on the same data as above:

13 operations.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo_weights_contig` queen, `geo_weights_row` | 1 334 multipolygons | 0.13 | 0.13 | 0.14 | — | — | — | — | 162 / — / 162 / — |
| `geo_weights_knn` 6, `geo_weights_row` | 300 000 points | 1.88 | 1.57 | 1.16 | — | — | — | — | 549 / — / 489 / — |
| `geo_moran` | 1 334 multipolygons | 0.10 | 0.10 | 0.11 | — | — | — | — | 40 / — / 36 / — |
| `geo_lisa` | 1 334 multipolygons | 0.09 | 0.08 | 0.08 | — | — | — | — | 42 / — / 42 / — |
| `geo_gi_star` | 1 334 multipolygons | 0.07 | 0.07 | 0.07 | — | — | — | — | 31 / — / 31 / — |
| `geo_geary` | 1 334 multipolygons | 0.09 | 0.08 | 0.10 | — | — | — | — | 45 / — / 41 / — |
| `geo_moran`, 6 nearest | 300 000 points | 2.34 | 1.33 | 1.36 | — | — | — | — | 210 / — / 192 / — |
| `geo_mean_center`, `geo_std_ellipse` | 300 000 points | 1.16 | 1.15 | 1.16 | — | — | — | — | 178 / — / 181 / — |
| `geo_kde_bandwidth` | 300 000 points | 1.17 | 1.18 | 1.17 | — | — | — | — | 105 / — / 105 / — |
| `geo_hex_bin` 0.05 | 300 000 points | 0.68 | 0.49 | 0.33 | — | — | — | — | 369 / — / 386 / — |
| `geo_square_grid` 0.01 | 114 polygons | 0.03 | 0.03 | 0.03 | — | — | — | — | 38 / — / 38 / — |
| `st_generatepoints` 20 | 1 334 multipolygons | 8.31 | 8.32 | 8.33 | — | — | — | — | 859 / — / 859 / — |
| `geo_kest` | 300 000 points | 0.18 | 0.15 | 0.15 | — | — | — | — | 62 / — / 63 / — |

</details>

Against R, measured on 2026-12-22 with the Rust build of SuperDB of that day (not measured again), on the 1 334
municipalities and the 3 617 public schools of Québec; each measure, with its data, is in the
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

## Work in Progress

The engine patches measured here are public: the branch
[`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine) of `gillesclement1/super`, discussed
in [superdb/super#7879](https://github.com/superdb/super/issues/7879).  Its fixes are proposed upstream in
[superdb/super#7876](https://github.com/superdb/super/pull/7876) and
[superdb/super#7891](https://github.com/superdb/super/pull/7891).  The BSUP writer, which holds most of the gap that
remains on constructors, accessors and transformations, is the next engine item.  This page is updated at the end of
each cycle, with the same method and the same check of the answers.

## Method

<a id="engine"></a>
| Item | Setting |
|---|---|
| SuperDB engine | `superdb/super` at `4d8853bce`, with patches 1 to 31 of the public branch [`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine) (commit [`4abd2a244`](https://github.com/gillesclement1/super/commit/4abd2a244)): the fixes proposed in [#7876](https://github.com/superdb/super/pull/7876) and [#7891](https://github.com/superdb/super/pull/7891); the engine items of [#7879](https://github.com/superdb/super/issues/7879) (`pack` and `unpack`, `map` with arguments, `reduce`, `range`, `values` and `where` on several threads, zone-map pruning through user functions, generic array primitives, pruning of unused library declarations, a BSUP writer that encodes column frames on several threads); then 24, a function of one argument evaluated once per distinct value; 25, `search_sorted`; 26, a lambda of arithmetic evaluated in one pass; 27, a fix of the type checker; 28, scopes in the semantic pass; 29, `unnest` gives its values a slice of rows at a time; 30, type lookup under the read lock; 31, the values of a function's memo evaluated on several threads.  Patch 32 (`unnest` slices only long outputs) came after this campaign.  Threads are set with the environment variable `SUPER_THREADS` (1, 2, or 0 for one per core). |
| Stored bounding box | not used in this campaign. |
| DuckDB | 2.0.1, official macOS arm64 CLI, `spatial` extension; default settings (14 threads, 80 % memory limit), plus `geometry_always_xy = true`. |
| PostGIS | PostgreSQL 19.0, PostGIS 3.7.0, in a Docker container limited to 14 CPUs and 6 GB; default settings (`max_parallel_workers_per_gather` 2); GiST indexes on the layers of the joins and of the nearest neighbours. |
| Reference times | DuckDB and PostGIS were measured on 2026-12-24 and not again: same machine, same data, same versions; they will be measured again the same day as SuperDB at the end of the cycle.  That day they gave the same times as on 2026-12-23 (mean ratios 1.00 and 1.02). |
| Rounds | 3 rounds, median kept; on 2026-12-24, the systems were interleaved in a rotating order. |
| SuperDB time | the whole `super` process: start-up, parsing of the library, reading the BSUP input, writing the BSUP output.  For the operators that need a preparation (`geo_relate`, `geo_de9im_staged`, `geo_knn`…), the whole chain, preparation included. |
| DuckDB time | the whole CLI process, start-up and `LOAD spatial` included (0.05 s), output written to Parquet. |
| PostGIS time | the statement alone in a running server (`\timing`), connection excluded, output written with `COPY` to a binary file. |
| Memory | peak resident memory of the process (SuperDB, DuckDB); for PostGIS, the peak of the server process and its workers, sampled every 10 ms. |
| Share of BSUP writing | for 14 constructors, accessors and transformations, the time of `super -f bsup` copying the output of the query, against the time of the query; median of 3, on 14 and 2 threads. |
| Loading | not timed: each system reads the same layers once beforehand (SuperDB: typed BSUP; DuckDB: `GEOMETRY` tables; PostGIS: `geometry(4326)` tables and `geography` copies). |
| Same answers | on 2026-12-24, every output of DuckDB and PostGIS was read back and compared with SuperDB's, row by row: positions within 1e-9 degree (1e-8 for geodesic functions, 1e-6 m after `st_transform`), numbers within 1e-12 relative (1e-6 for geodesic measures), texts identical.  An operation with one differing row is not compared.  On 2026-12-26, SuperDB gives the same answers on 1, 2 and 14 threads, and the same answers as version 2.0 on every compared operation.  Seven drivers (build, overlay, buffer, repair, subdivision) differ from 2.0 in 1 to 27 rows, in the structure of the result; they are not compared with the others. |

| Data | Rows |
|---|---|
| Municipalities of Québec | 1 334 multipolygons; ten times, 13 340 multipolygons, 3.1 million positions |
| Their outer rings | 1 334 or 13 340 lines; 1 334 pairs of consecutive rings |
| Points over Québec | 1 million, 300 000, and 20 000 queries for the nearest neighbours |
| Point × polygon and point × line pairs | 50 000, each point paired with one municipality by a code |
| A second polygon layer | 1 446 multipolygons, and 31 688 multilinestrings, against the 1 334 municipalities |
| Overlay and build | 114 polygons with a grid of 476 cells; 1 334 polygons with a grid of 432 cells |
| Text and binary inputs | 13 340 WKT and GeoJSON texts; 13 340 encoded polylines; 500 WKB multipolygons; 300 000 geohashes; 13 340 multipolygons in GeoParquet |

<a id="update"></a>
## Keeping This Page Up to Date

At the end of each cycle:

1. Update the table at the top: dates, engine commit and patches, library commit, versions of DuckDB and PostGIS,
   and say whether DuckDB and PostGIS were measured again.
2. Replace the two summary tables and the folded table of each family; keep the same families and the same order.
3. Update the **Result** and **Where the time goes** rows of each family; a cause is written only when it is measured.
4. Add a line to the [log](#log).
5. Keep the anchors: the pages of the book link to `#joins-and-relations`, `#predicates`,
   `#neighbours-and-clusters`, `#measures`, `#transformations`, `#constructors-and-accessors`, `#reading-formats`,
   `#writing-formats` and `#statistics`.
6. Colour the SuperDB time of the summary tables from the ratio of the row (`bm-ahead` below 0.9, `bm-level` from
   0.9 to 1.5, `bm-behind` above 1.5; classes in `theme/benchmarks.css`).

## Log

| Date | Change |
|---|---|
| 2026-12-26 | Interim update, SuperDB only: engine `spatial-engine` with patches 1 to 31 (`4abd2a244`), library `main` (`31a3655`); DuckDB and PostGIS still from 2026-12-24, to be measured again the same day at the end of the cycle.  Predicates ahead of DuckDB; a setback on the nearest neighbours (patch 29, fixed by patch 32 after the campaign); measures on projected coordinates now planar. |
| 2026-12-25 | SuperDB measured again: engine with the 27 patches of `spatial-engine` (`a2e40ec2f`), library `main` (`891f060`); DuckDB and PostGIS from 2026-12-24.  New family Preparation and simplification; SuperDB times of 13 statistics operators; share of BSUP writing for constructors, accessors and transformations. |
| 2026-12-25 | The yellow colour now covers the ratios from 0.9 to 1.5 (close); red starts above 1.5. |
| 2026-12-25 | Colours on the SuperDB times of the summary tables.  Earlier single measures removed: their figures are now on the pages of the functions, or replaced by the families. |
| 2026-12-25 | Page rebuilt by family, against DuckDB and PostGIS (campaign of 2026-12-24: engine `4d8853bce` + 20 patches, library `161e1d0`). |
| 2026-12-23 | Version 2.0 against 1.x, and a first comparison with DuckDB and PostGIS (engine `4d8853b`, library 2.0.0). |
| 2026-12-22 | Spatial statistics against R. |
