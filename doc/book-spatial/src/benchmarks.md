# Benchmarks

| | |
|---|---|
| **Last updated** | 2026-12-26 (end of cycle 7) |
| **Measured** | SuperDB, DuckDB and PostGIS: 2026-12-26, **same day, same machine**.  Statistics against R: 2026-12-22 |
| **SuperDB** | Rust engine of [superdb/super](https://github.com/superdb/super) at commit [`4d8853bce`](https://github.com/superdb/super/commit/4d8853bce), with patches 1 to 35 of the public branch [`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine), commit [`08adb69da`](https://github.com/gillesclement1/super/commit/08adb69da) (see [Engine](#engine)) |
| **Extension** | `main` at commit [`1778d8a`](https://github.com/gillesclement1/superdb-spatial-extension/commit/1778d8a) |
| **DuckDB** | 2.0.1 with the `spatial` extension, 14 threads |
| **PostgreSQL** | 19.0 with PostGIS 3.7.0 (GEOS 3.15.1, PROJ 9.9.0), at most 2 parallel workers per query |
| **Machine** | one laptop: Apple M4 Max, 14 cores, 36 GB, macOS |

This page compares the extension with DuckDB and PostGIS, family by family, on the same data and with the same
answers.  It is written for the SuperDB team, who can see where the engine spends the time, and for users, who can
see what the figures mean for the [Common uses](#impact-on-common-uses) of the book.  It is updated at the end of
each cycle of engine and library work: each update adds a line to the [log](#log) and replaces the tables.

The figures are observed, not guaranteed.  They are medians of 3 runs on one machine that was running other work at
the same time (load average 2.0 to 6.6 during the SuperDB runs, 1.7 to 2.8 during those of DuckDB and PostGIS).

## Summary by Family

**Ratio** = SuperDB time ÷ the other system's time, wall clock.  Below 1, SuperDB is faster.  Each ratio is the
geometric mean over the operations of the family that both systems ran with the same answer on every row.  An
operation counts as **ahead** below 0.8, **level** from 0.8 to 1.25, and **behind** above 1.25.  The totals add the
times of those same operations.  The memory ratio is the geometric mean of the peak memory ratios.

### Against DuckDB, 14 Threads Each

| Family | Operations measured | Compared | SuperDB, 14 threads (s) | DuckDB, 14 threads (s) | Time ratio (geo. mean) | Memory ratio (geo. mean) | Ahead / level / behind |
|---|---:|---:|---:|---:|---:|---:|---|
| [Joins and relations](#joins-and-relations) | 6 | 1 | <span class="bm-ahead">3.14</span> | 12.98 | 0.24 | 4.82 | 1/0/0 |
| [Predicates](#predicates) | 7 | 6 | <span class="bm-ahead">0.39</span> | 0.61 | 0.65 | 2.39 | 5/1/0 |
| [Neighbours and clusters](#neighbours-and-clusters) | 3 | 0 | — | — | — | — | — |
| [Measures](#measures) | 18 | 9 | <span class="bm-ahead">2.38</span> | 3.24 | 0.76 | 2.61 | 5/1/3 |
| [Transformations](#transformations) | 14 | 6 | <span class="bm-level">0.95</span> | 0.85 | 1.18 | 1.94 | 2/0/4 |
| [Constructors and accessors](#constructors-and-accessors) | 14 | 13 | <span class="bm-level">1.47</span> | 1.20 | 0.98 | 0.94 | 5/3/5 |
| [Overlay and build](#overlay-and-build) | 9 | 0 | — | — | — | — | — |
| [Preparation and simplification](#preparation-and-simplification) | 6 | 0 | — | — | — | — | — |
| [Reading formats](#reading-formats) | 7 | 4 | <span class="bm-behind">11.12</span> | 0.58 | 16.69 | 2.79 | 0/0/4 |
| [Writing formats](#writing-formats) | 10 | 2 | <span class="bm-behind">1.01</span> | 0.28 | 3.82 | 2.17 | 0/0/2 |
| [Spatial statistics](#statistics) | 13 | 0 | — | — | — | — | — |
| **All** | 107 | 41 | <span class="bm-level">20.46</span> | 19.74 | 1.22 | 1.81 | 18/5/18 |

Colour of the SuperDB time, from the time ratio of the row: <span class="bm-ahead">faster, below 0.9</span>,
<span class="bm-level">close, 0.9 to 1.5</span>, <span class="bm-behind">slower, above 1.5</span>.

### Against PostGIS, SuperDB on 2 Threads

PostgreSQL runs a query on at most 2 parallel workers by default, so SuperDB runs on 2 threads here.

| Family | Operations measured | Compared | SuperDB, 2 threads (s) | PostGIS, ≤ 2 workers (s) | Time ratio (geo. mean) | Memory ratio (geo. mean) | Ahead / level / behind |
|---|---:|---:|---:|---:|---:|---:|---|
| [Joins and relations](#joins-and-relations) | 6 | 2 | <span class="bm-ahead">7.79</span> | 50.07 | 0.20 | 7.08 | 2/0/0 |
| [Predicates](#predicates) | 7 | 7 | <span class="bm-level">1.34</span> | 0.96 | 1.44 | 3.46 | 0/0/7 |
| [Neighbours and clusters](#neighbours-and-clusters) | 3 | 2 | <span class="bm-level">5.75</span> | 5.39 | 1.06 | 10.35 | 0/2/0 |
| [Measures](#measures) | 18 | 15 | <span class="bm-ahead">5.63</span> | 6.20 | 0.90 | 2.36 | 6/4/5 |
| [Transformations](#transformations) | 14 | 8 | <span class="bm-level">2.49</span> | 3.06 | 1.25 | 2.61 | 4/0/4 |
| [Constructors and accessors](#constructors-and-accessors) | 14 | 14 | <span class="bm-level">1.55</span> | 1.39 | 1.18 | 2.45 | 4/2/8 |
| [Overlay and build](#overlay-and-build) | 9 | 0 | — | — | — | — | — |
| [Preparation and simplification](#preparation-and-simplification) | 6 | 0 | — | — | — | — | — |
| [Reading formats](#reading-formats) | 7 | 5 | <span class="bm-behind">11.43</span> | 1.25 | 17.02 | 4.34 | 0/0/5 |
| [Writing formats](#writing-formats) | 10 | 9 | <span class="bm-behind">9.74</span> | 1.03 | 9.86 | 4.69 | 0/0/9 |
| [Spatial statistics](#statistics) | 13 | 0 | — | — | — | — | — |
| **All** | 107 | 62 | <span class="bm-behind">45.72</span> | 69.36 | 1.80 | 3.17 | 16/8/38 |

In short:

| Where SuperDB stands | Families |
|---|---|
| Ahead of both | [Joins and relations](#joins-and-relations): 2.7 to 9 times faster; [Measures](#measures): ratio 0.76 against DuckDB, 0.90 against PostGIS |
| Ahead of DuckDB, close to PostGIS | [Predicates](#predicates): ratio 0.65 against DuckDB, 1.44 against PostGIS |
| Close (ratio 0.9 to 1.5) | [Constructors and accessors](#constructors-and-accessors) (0.98 against DuckDB, slightly ahead), [Transformations](#transformations), [Neighbours and clusters](#neighbours-and-clusters) against PostGIS (ratio 1.06) |
| Far behind | [Reading formats](#reading-formats) (17 times) and [Writing formats](#writing-formats) (4 to 10 times) |
| Not compared | [Overlay and build](#overlay-and-build), [Preparation and simplification](#preparation-and-simplification): the others refuse invalid input or use another algorithm; [Spatial statistics](#statistics): compared with R |
| Memory | SuperDB uses more memory in most operations: 1.8 times DuckDB's and 3.2 times PostGIS's, in geometric mean |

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

6 operations. Against DuckDB (1): 3.14 s against 12.98 s, ratio 0.24, memory 4.82. Against PostGIS (2): 7.79 s against 50.07 s, ratio 0.20, memory 7.08.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo_locate` (point in polygon) | 1 M points × 1 334 polygons | 7.95 | 7.91 | 7.92 | — | — | — | — | 1 723 / — / 1 620 / — |
| `geo_relate` (intersects, within) | 1 446 × 1 334 polygons | 3.28 | 3.51 | 3.14 | 12.98 | 9.59 | 0.24 | 0.37 | 1 586 / 329 / 1 347 / 245 |
| `geo_de9im_staged` (matrices) | 1 446 × 1 334 polygons | 3.71 | 4.28 | 4.05 | — | 40.48 | — | 0.11 | 1 702 / — / 1 557 / 171 |
| `geo_intersection_area` | 1 446 × 1 334 polygons | 8.68 | 8.94 | 8.66 | — | — | — | — | 1 702 / — / 1 557 / — |
| `geo_area_shares` | 1 446 × 1 334 polygons | 8.73 | 8.98 | 8.66 | — | — | — | — | 1 702 / — / 1 557 / — |
| `geo_length_in` | 31 688 lines × 1 334 polygons | 6.03 | 6.44 | 6.22 | — | — | — | — | 1 702 / — / 1 557 / — |

</details>

| | |
|---|---|
| **Result** | Ahead of both.  `geo_relate` of 1 446 polygons against 1 334: 3.1 s, against 13.0 s for DuckDB and 9.6 s for PostGIS.  The DE-9IM matrices of the same pairs: 4.3 s on 2 threads, against 40.5 s for PostGIS `ST_Relate`. |
| **Memory** | 1.3 to 1.7 GB at the peak, against 0.2 to 0.3 GB. |
| **Not compared** | `geo_locate` (0.5 % of points placed otherwise on a boundary), `geo_intersection_area` and `geo_area_shares` (GEOS refuses an invalid polygon of the data in both systems), `geo_length_in` (10 lengths of 34 508 differ). |
| **Where the time goes** | A net advantage of SuperDB: the operators work on the tables of edges and bands that [geo_prepare](super-sql/operators/geo_prepare.md) stores in the database.  The times include that preparation.  These operators stay on one thread: about the same time on 1, 2 and 14. |
| **For the Common uses** | Relating two whole layers (which parks cross a county limit, which zones share a border, the area of each zone in each municipality) is where the extension is fastest.  Plan about 2 GB of memory for layers of a few thousand polygons. |

### Predicates

Covers the [Predicates](super-sql/functions/st_predicates.md) (`st_intersects`, `st_contains`, `st_within`,
`st_covers`, `st_disjoint`…), [st_dwithin](super-sql/functions/st_measures.md#st_dwithin), and `st_isclosed`,
`st_isempty` of the [Accessors](super-sql/functions/st_accessors.md).

7 operations. Against DuckDB (6): 0.39 s against 0.61 s, ratio 0.65, memory 2.39. Against PostGIS (7): 1.34 s against 0.96 s, ratio 1.44, memory 3.46.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_intersects`, point × polygon | 50 000 point × polygon pairs | 0.12 | 0.08 | 0.07 | 0.11 | 0.059 | 0.64 | 1.36 | 210 / 74 / 164 / 45 |
| `st_contains`, point × polygon | 50 000 point × polygon pairs | 0.12 | 0.08 | 0.06 | 0.11 | 0.060 | 0.55 | 1.33 | 210 / 74 / 171 / 45 |
| `st_within`, point × polygon | 50 000 point × polygon pairs | 0.12 | 0.08 | 0.06 | 0.11 | 0.059 | 0.55 | 1.36 | 206 / 74 / 169 / 50 |
| `st_covers`, point × polygon | 50 000 point × polygon pairs | 0.12 | 0.08 | 0.07 | 0.11 | 0.058 | 0.64 | 1.38 | 204 / 75 / 165 / 45 |
| `st_disjoint`, point × polygon | 50 000 point × polygon pairs | 0.12 | 0.08 | 0.07 | 0.11 | 0.059 | 0.64 | 1.36 | 207 / 74 / 163 / 45 |
| `st_dwithin`, point × polygon, 1 000 m | 50 000 point × polygon pairs | 1.18 | 0.89 | 0.56 | — | 0.641 | — | 1.39 | 333 / — / 221 / 49 |
| `st_isclosed`, `st_isempty` | 13 340 lines | 0.06 | 0.05 | 0.06 | 0.06 | 0.025 | 1.00 | 2.00 | 109 / 99 / 107 / 51 |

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

3 operations. Against PostGIS (2): 5.75 s against 5.39 s, ratio 1.06, memory 10.35.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo_knn`, 8 nearest | 20 000 × 300 000 points | 2.25 | 2.69 | 2.01 | — | 2.72 | — | 0.99 | 880 / — / 871 / 87 |
| `geo_knn_others`, 8 nearest | 300 000 points | 2.51 | 3.06 | 2.29 | — | 2.67 | — | 1.15 | 930 / — / 921 / 86 |
| `geo_dbscan`, 300 m, 5 points | 300 000 points | 3.62 | 3.45 | 2.89 | — | — | — | — | 2 221 / — / 2 224 / — |

</details>

| | |
|---|---|
| **Result** | The 8 nearest of 300 000 points for 20 000 queries: 2.0 s on 14 threads and 2.7 s on 2, against 2.72 s for PostGIS with its GiST index (ratio 0.99; 1.15 for `geo_knn_others`).  DuckDB was not compared. |
| **Setback fixed** | Patch 29 gave the values of `unnest` a slice of rows at a time, cut too fine for these queries: in the interim update, `geo_knn` took 3.9 s on 2 threads.  Patch 32 slices only long outputs and brings it back to 2.7 s. |
| **Not compared** | `geo_dbscan`: it measures geodesic distances, the others planar ones. |
| **Memory** | About 0.9 GB at the peak, against 90 MB for PostGIS; 2.2 GB for `geo_dbscan`. |
| **Where the time goes** | No persistent index: the candidates are built in each query, and that preparation is in the time.  PostGIS reads a GiST index built beforehand (0.9 s for all the layers, not counted). |
| **For the Common uses** | Nearest stations, clusters of restaurants: 2 to 3 s for hundreds of thousands of points.  Plan 1 to 2 GB of memory. |

### Measures

Covers the [Measures](super-sql/functions/st_measures.md), [Geodesy](super-sql/functions/geo_geodesy.md),
[Sphere Distance and Closest Point](super-sql/functions/st_closest.md),
[Comparing Two Geometries](super-sql/functions/st_compare.md), [Azimuth and Projection](super-sql/functions/st_azimuth.md),
[geo_area](super-sql/operators/geo_area.md), the [geo_* distance](super-sql/operators/geo_measures.md) operators,
the [Bounding Box](super-sql/functions/st_bbox.md) and `st_x`, `st_y`, `st_npoints` of the
[Accessors](super-sql/functions/st_accessors.md).

18 operations. Against DuckDB (9): 2.38 s against 3.24 s, ratio 0.76, memory 2.61. Against PostGIS (15): 5.63 s against 6.20 s, ratio 0.90, memory 2.36.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `geo_area` (operator, geodesic) | 13 340 multipolygons | 1.23 | 1.05 | 1.03 | 0.77 | 0.589 | 1.34 | 1.78 | 850 / 121 / 770 / 87 |
| `st_area` | 13 340 multipolygons | 0.93 | 0.60 | 0.35 | 0.81 | 0.546 | 0.43 | 1.10 | 493 / 121 / 244 / 83 |
| `st_perimeter` | 13 340 multipolygons | 1.26 | 0.79 | 0.31 | 0.80 | 0.487 | 0.39 | 1.62 | 584 / 122 / 265 / 96 |
| `st_length` | 13 340 lines | 0.81 | 0.52 | 0.26 | 0.46 | 0.326 | 0.57 | 1.60 | 469 / 99 / 155 / 85 |
| `st_npoints`, `st_numgeometries` | 13 340 multipolygons | 0.05 | 0.05 | 0.05 | 0.07 | 0.043 | 0.71 | 1.16 | 180 / 122 / 180 / 95 |
| `st_centroid` | 13 340 multipolygons | 0.23 | 0.16 | 0.11 | 0.08 | 0.052 | 1.38 | 3.08 | 392 / 122 / 244 / 74 |
| `st_envelope`, `st_xmin`, `st_ymax` | 13 340 multipolygons | 0.30 | 0.22 | 0.15 | — | — | — | — | 449 / — / 221 / — |
| `geo_bbox` | 13 340 multipolygons | 0.16 | 0.12 | 0.09 | 0.09 | — | 1.00 | — | 303 / 124 / 204 / — |
| `geo_point_on_surface` (operator) | 13 340 multipolygons | 0.36 | 0.24 | 0.15 | 0.09 | 0.068 | 1.67 | 3.53 | 439 / 145 / 234 / 73 |
| `st_x`, `st_y` | 1 M points | 0.03 | 0.03 | 0.03 | 0.07 | 0.144 | 0.43 | 0.21 | 36 / 146 / 27 / 31 |
| `st_distance`, point × polygon | 50 000 point × polygon pairs | 1.17 | 0.88 | 0.56 | — | — | — | — | 336 / — / 220 / — |
| `st_distancesphere`, point × point | 1 M points | 0.17 | 0.17 | 0.17 | — | 0.193 | — | 0.88 | 36 / — / 31 / 61 |
| `st_distancesphere`, point × ring | 50 000 point × line pairs | 0.51 | 0.29 | 0.24 | — | 1.11 | — | 0.26 | 264 / — / 116 / 50 |
| `st_azimuth`, `st_project` | 1 M points | 0.79 | 0.47 | 0.17 | — | 0.436 | — | 1.08 | 166 / — / 64 / 58 |
| `st_closestpoint` | 50 000 point × line pairs | 0.86 | 0.50 | 0.48 | — | 0.837 | — | 0.60 | 353 / — / 172 / 41 |
| `st_shortestline` | 50 000 point × line pairs | 0.88 | 0.52 | 0.61 | — | 0.840 | — | 0.62 | 412 / — / 177 / 51 |
| `st_maxdistance` | 50 000 point × polygon pairs | 0.07 | 0.06 | 0.05 | — | 0.254 | — | 0.24 | 120 / — / 99 / 45 |
| `st_hausdorffdistance` | 1 334 line pairs | 0.19 | 0.18 | 0.20 | — | 0.269 | — | 0.67 | 159 / — / 145 / 36 |

</details>

| | |
|---|---|
| **Result** | Against DuckDB on 14 threads: ahead on `st_area` (0.35 s against 0.81 s), `st_perimeter` (0.31 s against 0.80 s), `st_length` and `st_x`, `st_y`.  Against PostGIS on 2 threads: ahead on the distances (`st_closestpoint`, `st_shortestline`, `st_distancesphere`, `st_maxdistance`, `st_hausdorffdistance`), level on `st_area`, `st_npoints` and `st_azimuth`. |
| **Behind** | `st_centroid` (1.4 times DuckDB, 3 times PostGIS), `geo_point_on_surface` (1.7 times DuckDB, 3.5 times PostGIS; 6 to 8 times before), the `geo_area` operator (1.3 times DuckDB, 1.8 times PostGIS), and `st_perimeter`, `st_length` against PostGIS on 2 threads (1.6 times). |
| **Projected coordinates** | New: a geometry with a coordinate beyond 360 is now measured in the plane, in the units of its coordinates, as PostGIS on `geometry`: the measures, `st_azimuth`, `st_project`, linear referencing, `st_segmentize`, and the operators `geo_area`, `geo_near_boxes` and `geo_point_distance` (see [Changes](changes.md#2026-12-25-stored-bounding-box-threads-generic-array-primitives-needs-the-experimental-engine)).  The layers of this bench are in longitude and latitude: their answers do not change. |
| **Where the time goes** | The work per position, written in SuperSQL.  The threads help a layer of many rows (`st_perimeter` 1.26 s on 1 thread, 0.31 s on 14).  `st_hausdorffdistance` of 1 334 pairs now takes 0.20 s (5.1 s on 2026-12-24).  The `geo_area` operator takes 1.0 s on 14 threads: patch 31 had made it 2.45 s (interim update), patch 33 fixes that.  `geo_point_on_surface` now computes each row with one function instead of joins: 0.24 s on 2 threads instead of 0.55 s, and no longer limited to 4 096 crossings per polygon. |
| **For the Common uses** | Areas, lengths and perimeters of a whole layer of 13 340 multipolygons take about 0.3 s on 14 threads, faster than DuckDB.  Distances between a point and a ring, closest points and Hausdorff distances are faster than PostGIS. |

### Transformations

Covers [Projections](super-sql/functions/st_transform.md), [Affine, Grid and Clip](super-sql/functions/st_affine.md),
[Linear Referencing](super-sql/functions/st_linear_referencing.md), [Lines](super-sql/functions/st_lines.md),
[Hulls and Enclosing Shapes](super-sql/functions/st_hulls.md) and `st_expand` of the
[Bounding Box](super-sql/functions/st_bbox.md).

14 operations. Against DuckDB (6): 0.95 s against 0.85 s, ratio 1.18, memory 1.94. Against PostGIS (8): 2.49 s against 3.06 s, ratio 1.25, memory 2.61.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_transform` 4326 → 32198, points | 300 000 points | 0.04 | 0.04 | 0.04 | 0.09 | 0.066 | 0.44 | 0.61 | 39 / 102 / 31 / 83 |
| `st_transform` 4326 → 32198, polygons | 13 340 multipolygons | 0.32 | 0.30 | 0.23 | 0.40 | 0.172 | 0.57 | 1.74 | 509 / 210 / 430 / 106 |
| `st_translate` | 13 340 multipolygons | 0.25 | 0.23 | 0.23 | 0.10 | 0.064 | 2.30 | 3.59 | 551 / 189 / 402 / 95 |
| `st_rotate` | 13 340 multipolygons | 0.18 | 0.18 | 0.16 | 0.10 | 0.065 | 1.60 | 2.77 | 518 / 190 / 460 / 98 |
| `st_affine` | 13 340 multipolygons | 0.22 | 0.20 | 0.21 | 0.10 | 0.070 | 2.10 | 2.86 | 525 / 189 / 401 / 84 |
| `st_snaptogrid` 0.001 | 13 340 multipolygons | 1.09 | 0.82 | 0.69 | — | — | — | — | 603 / — / 390 / — |
| `st_expand` | 13 340 multipolygons | 0.11 | 0.09 | 0.08 | 0.06 | — | 1.33 | — | 318 / 123 / 230 / — |
| `st_clipbybox2d` | 13 340 multipolygons | 2.50 | 1.59 | 1.47 | — | — | — | — | 454 / — / 273 / — |
| `st_segmentize` 500 m | 1 334 multipolygons | 1.05 | 1.04 | 1.05 | — | — | — | — | 149 / — / 129 / — |
| `st_lineinterpolatepoint` | 13 340 lines | 0.86 | 0.56 | 0.29 | — | 0.845 | — | 0.66 | 489 / — / 182 / 83 |
| `st_linesubstring` | 13 340 lines | 0.93 | 0.64 | 0.35 | — | 1.14 | — | 0.56 | 495 / — / 230 / 83 |
| `st_linelocatepoint` | 50 000 point × line pairs | 0.44 | 0.34 | 0.32 | — | 0.637 | — | 0.53 | 215 / — / 145 / 58 |
| `st_convexhull` | 1 334 multipolygons | 5.91 | 3.83 | 4.33 | — | — | — | — | 750 / — / 676 / — |
| `st_orientedenvelope`, `st_minimumboundingcircle` | 1 334 multipolygons | 12.56 | 7.80 | 8.87 | — | — | — | — | 873 / — / 786 / — |

</details>

| | |
|---|---|
| **Result** | `st_transform` is ahead of DuckDB (0.23 s against 0.40 s for 13 340 multipolygons).  Linear referencing is ahead of PostGIS (0.53 to 0.66 of its time).  The affine functions are 1.6 to 2.3 times DuckDB and 2.8 to 3.6 times PostGIS. |
| **Not compared** | `st_snaptogrid`, `st_clipbybox2d`, `st_segmentize`, and the hulls (`st_convexhull` 5.9 s on 1 thread and 3.8 s on 2, `st_orientedenvelope` 12.6 s and 7.8 s, on the 1 334 municipalities). |
| **Where the time goes** | Writing the BSUP output takes a large share of the time (below).  The BSUP writer is an engine item (see [Work in Progress](#work-in-progress)). |
| **Share of BSUP writing** | Copying the output of the query alone (reading it, writing it as BSUP, starting the process) takes 31 to 59 % of the time of `st_translate`, `st_rotate` and `st_affine` on 14 threads, 23 % for `st_transform`, 9 % for `st_expand`, which writes little.  An upper bound: the copy includes reading and the start of the process. |
| **For the Common uses** | Reprojecting a layer is faster than in DuckDB.  Moving points along 13 340 lines takes 0.3 s on 14 threads. |

### Constructors and Accessors

Covers the [Accessors](super-sql/functions/st_accessors.md), the [Constructors](super-sql/functions/st_constructors.md),
the [Editors](super-sql/functions/st_editors.md) and [Collections and Extent](super-sql/functions/st_collections.md).

14 operations. Against DuckDB (13): 1.47 s against 1.20 s, ratio 0.98, memory 0.94. Against PostGIS (14): 1.55 s against 1.39 s, ratio 1.18, memory 2.45.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_point`, `st_makepoint` (from numbers) | 1 M points | 0.03 | 0.02 | 0.02 | 0.08 | 0.233 | 0.25 | 0.09 | 62 / 274 / 32 / 39 |
| `st_makeenvelope` (from numbers) | 1 M points | 0.16 | 0.08 | 0.06 | 0.11 | 0.264 | 0.55 | 0.30 | 89 / 396 / 74 / 34 |
| `st_makeline`, point and point | 1 M points | 0.09 | 0.05 | 0.05 | 0.09 | 0.155 | 0.56 | 0.32 | 65 / 269 / 48 / 41 |
| `st_collect`, point and point | 1 M points | 0.10 | 0.06 | 0.05 | 0.09 | 0.242 | 0.56 | 0.25 | 61 / 289 / 41 / 40 |
| `st_makepolygon`, `st_polygon` | 13 340 lines | 0.20 | 0.20 | 0.21 | 0.09 | 0.060 | 2.33 | 3.33 | 402 / 176 / 372 / 67 |
| `st_collect_array` by group | 13 340 multipolygons | 0.25 | 0.24 | 0.26 | 0.14 | 0.076 | 1.86 | 3.16 | 644 / 467 / 551 / 105 |
| `st_extent` by group | 13 340 multipolygons | 0.11 | 0.10 | 0.08 | 0.07 | 0.039 | 1.14 | 2.56 | 345 / 122 / 316 / 96 |
| `st_geometryn`, `st_exteriorring`, `st_numinteriorrings` | 13 340 multipolygons | 0.12 | 0.10 | 0.11 | 0.08 | 0.048 | 1.38 | 2.08 | 231 / 172 / 224 / 79 |
| `st_pointn`, `st_startpoint`, `st_endpoint` | 13 340 lines | 0.03 | 0.03 | 0.03 | 0.06 | 0.034 | 0.50 | 0.88 | 109 / 101 / 109 / 79 |
| `st_reverse` | 13 340 multipolygons | 0.16 | 0.16 | 0.15 | 0.12 | 0.066 | 1.25 | 2.42 | 365 / 208 / 355 / 99 |
| `st_flipcoordinates`, `st_force2d` | 13 340 multipolygons | 0.26 | 0.23 | 0.21 | 0.10 | 0.059 | 2.10 | 3.90 | 575 / 198 / 419 / 90 |
| `st_multi` | 13 340 lines | 0.10 | 0.10 | 0.10 | 0.08 | 0.034 | 1.25 | 2.94 | 225 / 140 / 219 / 62 |
| `geo_to_multipolygon` | 13 340 multipolygons | 0.16 | 0.14 | 0.14 | 0.09 | 0.048 | 1.56 | 2.92 | 303 / 186 / 301 / 91 |
| `st_geometrytype`, `st_dimension`, `st_srid` | 13 340 multipolygons | 0.04 | 0.04 | 0.04 | — | 0.034 | — | 1.18 | 149 / — / 149 / 85 |

</details>

| | |
|---|---|
| **Result** | Ahead of both on building geometries from numbers (1 million points in 0.02 s, against 0.08 s for DuckDB and 0.25 s for PostGIS; envelopes, lines, collections of two points), and on `st_pointn` against DuckDB.  Behind on the functions that write a new geometry of every row (`st_flipcoordinates`, `st_makepolygon`: 2 to 4 times) and on `st_collect_array` by group.  `st_extent` by group reads the boxes without copying the positions (`_gt_box`): 0.10 s on 2 threads instead of 0.18 s, level with DuckDB. |
| **Where the time goes** | Mostly writing the BSUP output.  Parsing the library is no longer a fixed cost that counts: 0.01 s for `st.spq`, 0.03 s for the whole library (unused declarations are pruned, see [Engine](#engine)); DuckDB pays 0.05 s to start and load `spatial`. |
| **Share of BSUP writing** | Copying the output of the query alone takes 62 to 93 % of the time of the functions that write geometries (21 to 41 MB of output: `st_reverse`, `st_flipcoordinates`, `st_makepolygon`, `st_multi`…) on 14 threads, and 6 to 12 % of those that write little (`st_extent`, `st_geometrytype`).  An upper bound: the copy includes reading and the start of the process. |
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
| `geo-build.sh -polygons`, round trip | 114 polygons | 1.40 | 1.39 | 1.40 | — | — | — | — | 32 / — / 32 / — |
| `geo-build.sh -polygons`, round trip | 1 334 polygons | 5.12 | 5.04 | 4.99 | — | — | — | — | 233 / — / 223 / — |
| `geo-overlay.sh` intersection | 114 polygons × 476 cells | 1.97 | 1.98 | 1.98 | — | — | — | — | 82 / — / 82 / — |
| `geo-overlay.sh` union | 114 polygons × 476 cells | 1.36 | 1.36 | 1.38 | — | — | — | — | 82 / — / 81 / — |
| `geo-overlay.sh` intersection | 1 334 polygons × 432 cells | 11.22 | 10.67 | 11.20 | — | — | — | — | 426 / — / 402 / — |
| `geo-buffer.sh` 200 m | 114 polygons | 2.79 | 2.77 | 2.93 | — | — | — | — | 183 / — / 181 / — |
| `geo-makevalid.sh` | 114 polygons | 1.85 | 1.88 | 1.86 | — | — | — | — | 69 / — / 69 / — |
| `geo-subdivide.sh` 64 | 114 polygons | 9.63 | 9.71 | 9.67 | — | — | — | — | 72 / — / 71 / — |
| `geo-concavehull.sh` 0.3 | 114 polygons | 18.51 | 16.65 | 16.23 | — | — | — | — | 206 / — / 175 / — |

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
| `geo_prepare_valid`, `geo_valid_pairs` | 1 334 multipolygons | 6.92 | 7.25 | 7.02 | — | — | — | — | 1 922 / — / 1 928 / — |
| `geo_validate` | 1 334 multipolygons | 0.36 | 0.40 | 0.37 | — | — | — | — | 378 / — / 352 / — |
| `geo_prepare_valid`, `geo_valid_pairs` | 1 446 multipolygons | 9.06 | 9.03 | 8.91 | — | — | — | — | 1 315 / — / 1 307 / — |
| `geo_validate` | 1 446 multipolygons | 0.26 | 0.26 | 0.27 | — | — | — | — | 276 / — / 279 / — |
| coverage simplification (`dp-poly.sh`), 0.001° | 114 polygons | 1.32 | 1.32 | 1.33 | — | — | — | — | 43 / — / 43 / — |
| coverage simplification (`dp-poly.sh`), 0.001° | 1 334 multipolygons | 4.90 | 4.65 | 4.70 | — | — | — | — | 220 / — / 211 / — |

</details>

| | |
|---|---|
| **Not compared** | `geo_validate` has another definition of validity than `ST_IsValid`; the coverage simplification uses another algorithm than theirs. |
| **Where the time goes** | The preparation (`geo_prepare_valid`, `geo_valid_pairs`) holds most of the time and stays on one thread; the check itself is 0.3 to 0.4 s. |
| **For the Common uses** | Checking the 1 334 municipalities: 7 s and 2 GB of memory at the peak, once per layer.  Simplifying them as a coverage: 5 s. |

### Reading Formats

Covers [WKT, SVG, KML, GML, Geohash](super-sql/functions/st_formats.md),
[WKB, Polylines, Vector Tiles](super-sql/functions/st_binary.md) and
[geo_geoarrow_rows](super-sql/operators/geo_geoarrow.md), on input.

7 operations. Against DuckDB (4): 11.12 s against 0.58 s, ratio 16.69, memory 2.79. Against PostGIS (5): 11.43 s against 1.25 s, ratio 17.02, memory 4.34.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_geomfromtext` | 13 340 WKT texts | 6.56 | 6.56 | 6.59 | 0.25 | 0.406 | 26.36 | 16.16 | 703 / 180 / 703 / 80 |
| `st_geomfromgeojson` | 13 340 GeoJSON texts | 2.89 | 2.91 | 2.89 | 0.22 | 0.738 | 13.14 | 3.94 | 435 / 217 / 435 / 106 |
| `st_geomfromwkb` | 500 WKB multipolygons | 0.84 | 0.82 | 0.82 | 0.06 | 0.010 | 13.67 | 82.00 | 164 / 59 / 164 / 24 |
| `st_geomfromewkb` (hexadecimal) | 500 WKB multipolygons | 0.80 | 0.81 | 0.82 | 0.05 | 0.011 | 16.40 | 73.64 | 167 / 60 / 167 / 25 |
| `st_linefromencodedpolyline` | 13 340 encoded polylines | 16.44 | 11.05 | 14.70 | — | — | — | — | 760 / — / 339 / — |
| `st_pointfromgeohash` | 300 000 geohashes | 0.63 | 0.33 | 0.09 | — | 0.089 | — | 3.71 | 101 / — / 42 / 45 |
| `geo_geoarrow_rows` (GeoParquet) | 13 340 multipolygons (GeoParquet) | 0.83 | 0.64 | 0.53 | — | — | — | — | 551 / — / 399 / — |

</details>

| | |
|---|---|
| **Result** | Behind: `st_geomfromtext` 26 times DuckDB, `st_geomfromwkb` 14 times DuckDB and 82 times PostGIS.  `st_linefromencodedpolyline`: 16 s for 13 340 lines on 1 thread, 11 s on 2, 14 s on 14. |
| **Where the time goes** | The parser runs in SuperSQL, row by row, and gains nothing from the threads: the same time on 1, 2 and 14, except for the encoded polylines and geohashes. |
| **For the Common uses** | A one-time cost at load: 13 340 multipolygons in WKT take 6.6 s; in GeoParquet, with [geo_geoarrow_rows](super-sql/operators/geo_geoarrow.md), 0.5 s.  Read a layer once and store it typed in BSUP (see [Queries on Typed Geometries](super-sql/typed-geometries.md)); the later queries never read the text again. |

### Writing Formats

Covers [Output as Text](super-sql/functions/st_output.md), and on output the pages of
[WKT, SVG, KML, GML, Geohash](super-sql/functions/st_formats.md) and
[WKB, Polylines, Vector Tiles](super-sql/functions/st_binary.md).

10 operations. Against DuckDB (2): 1.01 s against 0.28 s, ratio 3.82, memory 2.17. Against PostGIS (9): 9.74 s against 1.03 s, ratio 9.86, memory 4.69.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `st_astext` | 13 340 multipolygons | 1.05 | 0.78 | 0.44 | — | 0.118 | — | 6.61 | 476 / — / 418 / 88 |
| `st_asewkt` | 13 340 multipolygons | 1.74 | 1.24 | 0.66 | — | 0.122 | — | 10.16 | 463 / — / 412 / 89 |
| `st_asgeojson` | 13 340 multipolygons | 1.24 | 0.90 | 0.58 | 0.19 | 0.128 | 3.05 | 7.03 | 503 / 289 / 446 / 87 |
| `st_assvg` | 13 340 multipolygons | 2.10 | 1.51 | 0.96 | — | 0.208 | — | 7.26 | 569 / — / 452 / 87 |
| `st_askml` | 13 340 multipolygons | 1.90 | 1.35 | 0.77 | — | 0.128 | — | 10.55 | 532 / — / 459 / 89 |
| `st_asgml` | 13 340 multipolygons | 2.01 | 1.36 | 0.76 | — | 0.140 | — | 9.71 | 633 / — / 461 / 89 |
| `st_asbinary` | 13 340 multipolygons | 0.57 | 0.45 | 0.43 | 0.09 | 0.056 | 4.78 | 8.04 | 496 / 184 / 431 / 84 |
| `st_ashexewkb` | 13 340 multipolygons | 0.80 | 0.66 | 0.55 | — | 0.102 | — | 6.47 | 734 / — / 691 / 91 |
| `st_asencodedpolyline` | 1 334 lines | 2.34 | 1.49 | 1.68 | — | 0.031 | — | 48.06 | 72 / — / 60 / 33 |
| `st_geohash` | 300 000 points | 0.62 | 0.34 | 0.10 | — | — | — | — | 110 / — / 49 / — |

</details>

| | |
|---|---|
| **Result** | Behind: 3 to 11 times, and 48 times for `st_asencodedpolyline` (75 on 2026-12-25). |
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
| `geo_weights_contig` queen, `geo_weights_row` | 1 334 multipolygons | 0.13 | 0.13 | 0.13 | — | — | — | — | 183 / — / 183 / — |
| `geo_weights_knn` 6, `geo_weights_row` | 300 000 points | 1.67 | 1.42 | 1.00 | — | — | — | — | 736 / — / 694 / — |
| `geo_moran` | 1 334 multipolygons | 0.10 | 0.09 | 0.10 | — | — | — | — | 39 / — / 36 / — |
| `geo_lisa` | 1 334 multipolygons | 0.08 | 0.08 | 0.08 | — | — | — | — | 41 / — / 42 / — |
| `geo_gi_star` | 1 334 multipolygons | 0.07 | 0.07 | 0.07 | — | — | — | — | 30 / — / 30 / — |
| `geo_geary` | 1 334 multipolygons | 0.09 | 0.09 | 0.09 | — | — | — | — | 44 / — / 40 / — |
| `geo_moran`, 6 nearest | 300 000 points | 2.36 | 1.34 | 1.37 | — | — | — | — | 205 / — / 191 / — |
| `geo_mean_center`, `geo_std_ellipse` | 300 000 points | 1.13 | 1.11 | 1.11 | — | — | — | — | 180 / — / 176 / — |
| `geo_kde_bandwidth` | 300 000 points | 1.18 | 1.18 | 1.19 | — | — | — | — | 105 / — / 111 / — |
| `geo_hex_bin` 0.05 | 300 000 points | 0.68 | 0.49 | 0.33 | — | — | — | — | 369 / — / 353 / — |
| `geo_square_grid` 0.01 | 114 polygons | 0.02 | 0.02 | 0.02 | — | — | — | — | 32 / — / 32 / — |
| `st_generatepoints` 20 | 1 334 multipolygons | 8.31 | 8.34 | 8.31 | — | — | — | — | 911 / — / 911 / — |
| `geo_kest` | 300 000 points | 0.18 | 0.16 | 0.16 | — | — | — | — | 66 / — / 65 / — |

</details>

Against R, measured on 2026-12-22 with the Rust build of SuperDB of that day (R was not run again), on the 1 334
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
| SuperDB engine | `superdb/super` at `4d8853bce`, with patches 1 to 35 of the public branch [`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine) (commit [`08adb69da`](https://github.com/gillesclement1/super/commit/08adb69da)): the fixes proposed in [#7876](https://github.com/superdb/super/pull/7876) and [#7891](https://github.com/superdb/super/pull/7891); the engine items of [#7879](https://github.com/superdb/super/issues/7879) (`pack` and `unpack`, `map` with arguments, `reduce`, `range`, `values` and `where` on several threads, zone-map pruning through user functions, generic array primitives, pruning of unused library declarations, a BSUP writer that encodes column frames on several threads); then 24, a function of one argument evaluated once per distinct value; 25, `search_sorted`; 26, a lambda of arithmetic evaluated in one pass; 27, a fix of the type checker; 28, scopes in the semantic pass; 29, `unnest` gives its values a slice of rows at a time; 30, type lookup under the read lock; 31, the values of a function's memo evaluated on several threads; 32, `unnest` slices only long outputs; 33, a recursive function is not spread for its memo; 34, a recursion is spread one piece per thread; 35, the optimizer no longer lifts a filter past a `values` that computes its field with a function, so that field is no longer computed twice.  Threads are set with the environment variable `SUPER_THREADS` (1, 2, or 0 for one per core). |
| Stored bounding box | not used in this campaign. |
| DuckDB | 2.0.1, official macOS arm64 CLI, `spatial` extension; default settings (14 threads, 80 % memory limit), plus `geometry_always_xy = true`. |
| PostGIS | PostgreSQL 19.0, PostGIS 3.7.0, in a Docker container limited to 14 CPUs and 6 GB; default settings (`max_parallel_workers_per_gather` 2); GiST indexes on the layers of the joins and of the nearest neighbours. |
| Reference times | DuckDB and PostGIS measured on 2026-12-26, the same day as SuperDB and on the same machine, with the same data and the same versions. |
| Rounds | 3 rounds of each system, median kept; DuckDB and PostGIS first, then SuperDB. |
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
| 2026-12-26 | End of cycle 7: engine `spatial-engine` with patches 1 to 35 (`08adb69da`), library `main` (`1778d8a`); DuckDB and PostGIS: the times of the same day as the line below.  `geo_point_on_surface` computes each row with one function (0.55 s to 0.24 s on 2 threads, no limit of 4 096 crossings per polygon); `st_extent` reads the boxes with `_gt_box` (0.18 s to 0.10 s); patch 34 fixes `st_extent` under patch 33; patch 35 stops a field computed by a function from being computed twice. |
| 2026-12-26 | End of cycle 6: SuperDB, DuckDB and PostGIS measured the same day, on the same machine; engine `spatial-engine` with patches 1 to 33 (`0ab5c91ee`), library `main` (`6010b8c`).  Patch 32 fixes the setback of the nearest neighbours (ratio 1.07 against PostGIS); patch 33 fixes the `geo_area` operator on 14 threads; the planar rule beyond 360 now covers directions, linear referencing, `st_segmentize` and the measure operators. |
| 2026-12-26 | Interim update, SuperDB only: engine `spatial-engine` with patches 1 to 31 (`4abd2a244`), library `main` (`31a3655`); DuckDB and PostGIS still from 2026-12-24, to be measured again the same day at the end of the cycle.  Predicates ahead of DuckDB; a setback on the nearest neighbours (patch 29, fixed by patch 32 after the campaign); measures on projected coordinates now planar. |
| 2026-12-25 | SuperDB measured again: engine with the 27 patches of `spatial-engine` (`a2e40ec2f`), library `main` (`891f060`); DuckDB and PostGIS from 2026-12-24.  New family Preparation and simplification; SuperDB times of 13 statistics operators; share of BSUP writing for constructors, accessors and transformations. |
| 2026-12-25 | The yellow colour now covers the ratios from 0.9 to 1.5 (close); red starts above 1.5. |
| 2026-12-25 | Colours on the SuperDB times of the summary tables.  Earlier single measures removed: their figures are now on the pages of the functions, or replaced by the families. |
| 2026-12-25 | Page rebuilt by family, against DuckDB and PostGIS (campaign of 2026-12-24: engine `4d8853bce` + 20 patches, library `161e1d0`). |
| 2026-12-23 | Version 2.0 against 1.x, and a first comparison with DuckDB and PostGIS (engine `4d8853b`, library 2.0.0). |
| 2026-12-22 | Spatial statistics against R. |
