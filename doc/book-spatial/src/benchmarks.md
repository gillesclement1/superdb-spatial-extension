# Benchmarks

| | |
|---|---|
| **Last updated** | 2026-12-26 (end of cycle 11, the last campaign) |
| **Measured** | SuperDB, DuckDB and PostGIS: 2026-12-26, **same day, same machine**, under a median load average of 6.1 (see [Method](#method)).  Statistics against R: 2026-12-22 |
| **SuperDB** | Rust engine of [superdb/super](https://github.com/superdb/super) at commit [`4d8853bce`](https://github.com/superdb/super/commit/4d8853bce), with patches 1 to 52 of the public branch [`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine), commit [`ec3c2faca`](https://github.com/gillesclement1/super/commit/ec3c2faca) (see [Engine](#engine)) |
| **Extension** | the library of `main` at commit [`2e42873`](https://github.com/gillesclement1/superdb-spatial-extension/commit/2e42873) |
| **DuckDB** | 2.0.1 with the `spatial` extension, 14 threads |
| **PostgreSQL** | 19.0 with PostGIS 3.7.0 (GEOS 3.15.1, PROJ 9.9.0), at most 2 parallel workers per query |
| **Machine** | one laptop: Apple M4 Max, 14 cores, 36 GB, macOS |

This page compares the extension with DuckDB and PostGIS, family by family, on the same data and with the same
answers.  It is written for the SuperDB team, who can see where the engine spends the time, and for users, who can
see what the figures mean for the [Common uses](#impact-on-common-uses) of the book.  Its figures are those of
cycle 11, the last campaign of engine and library work; the earlier campaigns are in the [log](#log).

The figures are observed, not guaranteed.  They are medians of 3 runs on one machine that was running other work at
the same time: the load average had a median of 6.1 during the campaign, on 14 cores, and the machine was never idle
in the two hours the campaign waited for it.  A heavier load slows every system; the ratios move less than the times.  The SuperDB and DuckDB times are those of the whole process, start-up and library included; the
PostGIS times are those of the statement alone, in a running server (see [Method](#method)).

## Summary by Family

**Ratio** = SuperDB time ÷ the other system's time, wall clock.  Below 1, SuperDB is faster.  Each ratio is the
geometric mean over the operations of the family that both systems ran with the same answer on every row; the
column **Compared** gives how many of the family's operations it rests on.  One scale classifies both an operation
and a family: **ahead** below 0.9, **level** from 0.9 to 1.5 inclusive, **behind** above 1.5.  The totals add the
times of those same operations.  The memory ratio is the geometric mean of the peak memory ratios.

Reading and writing of formats other than GeoJSON and GeoJSONSeq are left out; convert them with `ogr2ogr` (see
[File Formats](super-sql/preparer/formats.md)).

### Against DuckDB, 14 Threads Each

| Family | Operations measured | Compared | SuperDB, 14 threads (s) | DuckDB, 14 threads (s) | Time ratio (geo. mean) | Memory ratio (geo. mean) | Ahead / level / behind |
|---|---:|---:|---:|---:|---:|---:|---|
| [Joins and relations](#joins-and-relations) | 6 | 1 | <span class="bm-ahead">3.46</span> | 13.82 | 0.25 | 4.13 | 1/0/0 |
| [Predicates](#predicates) | 7 | 6 | <span class="bm-ahead">0.39</span> | 0.66 | 0.61 | 2.35 | 5/1/0 |
| [Neighbours and clusters](#neighbours-and-clusters) | 3 | 0 | — | — | — | — | — |
| [Measures](#measures) | 18 | 9 | <span class="bm-ahead">1.52</span> | 3.45 | 0.58 | 2.25 | 7/1/1 |
| [Transformations](#transformations) | 14 | 6 | <span class="bm-level">0.84</span> | 0.90 | 1.00 | 1.75 | 2/2/2 |
| [Constructors and accessors](#constructors-and-accessors) | 14 | 13 | <span class="bm-level">1.45</span> | 1.20 | 0.96 | 0.89 | 5/4/4 |
| [Overlay and build](#overlay-and-build) | 9 | 0 | — | — | — | — | — |
| [Preparation and simplification](#preparation-and-simplification) | 6 | 0 | — | — | — | — | — |
| [GeoJSON and GeoJSONSeq](#geojson-and-geojsonseq-reading-and-writing) | 2 | 2 | <span class="bm-behind">3.54</span> | 0.45 | 5.82 | 1.84 | 0/0/2 |
| [Spatial statistics](#statistics) | 13 | 0 | — | — | — | — | — |
| **All** | 92 | 37 | <span class="bm-ahead">11.20</span> | 20.48 | 0.84 | 1.58 | 20/8/9 |

Colour of the SuperDB time, from the time ratio of the row, on the same scale: <span class="bm-ahead">ahead, below
0.9</span>, <span class="bm-level">level, 0.9 to 1.5</span>, <span class="bm-behind">behind, above 1.5</span>.

### Against PostGIS, SuperDB on 2 Threads

PostgreSQL runs a query on at most 2 parallel workers by default, so SuperDB runs on 2 threads here.

| Family | Operations measured | Compared | SuperDB, 2 threads (s) | PostGIS, ≤ 2 workers (s) | Time ratio (geo. mean) | Memory ratio (geo. mean) | Ahead / level / behind |
|---|---:|---:|---:|---:|---:|---:|---|
| [Joins and relations](#joins-and-relations) | 6 | 2 | <span class="bm-ahead">7.92</span> | 44.37 | 0.21 | 6.90 | 2/0/0 |
| [Predicates](#predicates) | 7 | 7 | <span class="bm-level">1.16</span> | 1.05 | 1.22 | 3.44 | 0/6/1 |
| [Neighbours and clusters](#neighbours-and-clusters) | 3 | 2 | <span class="bm-ahead">3.49</span> | 5.89 | 0.59 | 10.45 | 2/0/0 |
| [Measures](#measures) | 18 | 15 | <span class="bm-ahead">4.23</span> | 6.42 | 0.69 | 2.08 | 8/5/2 |
| [Transformations](#transformations) | 14 | 8 | <span class="bm-level">1.89</span> | 3.23 | 0.99 | 2.21 | 4/1/3 |
| [Constructors and accessors](#constructors-and-accessors) | 14 | 14 | <span class="bm-level">1.55</span> | 1.42 | 1.18 | 2.50 | 4/2/8 |
| [Overlay and build](#overlay-and-build) | 9 | 0 | — | — | — | — | — |
| [Preparation and simplification](#preparation-and-simplification) | 6 | 0 | — | — | — | — | — |
| [GeoJSON and GeoJSONSeq](#geojson-and-geojsonseq-reading-and-writing) | 2 | 2 | <span class="bm-behind">3.91</span> | 0.92 | 5.16 | 4.72 | 0/0/2 |
| [Spatial statistics](#statistics) | 13 | 0 | — | — | — | — | — |
| **All** | 92 | 50 | <span class="bm-level">24.15</span> | 63.29 | 0.94 | 2.75 | 20/14/16 |

In short:

| Where SuperDB stands | Families |
|---|---|
| Ahead of both | [Joins and relations](#joins-and-relations): ratio 0.25 against DuckDB (1 operation of 6 compared), 0.21 against PostGIS (2 of 6), 3 to 8 times faster on those operations; [Measures](#measures): ratio 0.58 against DuckDB (9 of 18), 0.69 against PostGIS (15 of 18) |
| Ahead of PostGIS, not compared with DuckDB | [Neighbours and clusters](#neighbours-and-clusters): 0.59 against PostGIS (2 of 3) |
| Ahead of DuckDB, level with PostGIS | [Predicates](#predicates): ratio 0.61 against DuckDB (6 of 7), 1.22 against PostGIS (7 of 7; 6 operations level, 1 behind) |
| Level (ratio 0.9 to 1.5) | [Constructors and accessors](#constructors-and-accessors): 0.96 against DuckDB (13 of 14), 1.18 against PostGIS (14 of 14); [Transformations](#transformations): 1.00 (6 of 14) and 0.99 (8 of 14) |
| Behind | [GeoJSON and GeoJSONSeq](#geojson-and-geojsonseq-reading-and-writing): 5.82 against DuckDB (2 of 2), 5.16 against PostGIS (2 of 2) |
| Not compared | [Overlay and build](#overlay-and-build), [Preparation and simplification](#preparation-and-simplification): the others refuse invalid input or use another algorithm; [Spatial statistics](#statistics): compared with R |
| Memory | SuperDB uses more memory in most operations: 1.6 times DuckDB's and 2.8 times PostGIS's, in geometric mean |

## Impact on Common Uses

Each family below says which **Common uses** of the book it covers, what the gap means for them, and where the time
goes in the engine when it is known and measured.  The engine directions are discussed in the public issue
[superdb/super#7879](https://github.com/superdb/super/issues/7879).  The table of every operation of a family is
folded under it.

### Joins and Relations

Covers [spatial.locate](super-sql/operators/geo_locate.md), [spatial.relate](super-sql/operators/geo_relate.md),
[spatial.de9im_staged](super-sql/operators/geo_de9im.md), the [DE-9IM predicates](super-sql/functions/geo9_predicates.md),
and [spatial.intersection_area](super-sql/operators/geo_intersection_area.md) (with `spatial.area_shares` and
`spatial.length_in`).

6 operations. Against DuckDB (1): 3.46 s against 13.82 s, ratio 0.25, memory 4.13. Against PostGIS (2): 7.92 s against 44.37 s, ratio 0.21, memory 6.90.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.locate` (point in polygon) | 1 M points × 1 334 polygons | 8.79 | 8.70 | 8.57 | — | — | — | — | 1 663 / — / 1 698 / — |
| `spatial.relate` (intersects, within) | 1 446 × 1 334 polygons | 3.41 | 3.60 | 3.46 | 13.82 | 10.88 | 0.25 | 0.33 | 1 339 / 324 / 1 346 / 246 |
| `spatial.de9im_staged` (matrices) | 1 446 × 1 334 polygons | 3.85 | 4.32 | 4.13 | — | 33.49 | — | 0.13 | 1 628 / — / 1 486 / 171 |
| `spatial.intersection_area` | 1 446 × 1 334 polygons | 8.95 | 9.06 | 8.71 | — | — | — | — | 1 628 / — / 1 486 / — |
| `spatial.area_shares` | 1 446 × 1 334 polygons | 8.96 | 8.97 | 8.70 | — | — | — | — | 1 628 / — / 1 486 / — |
| `spatial.length_in` | 31 688 lines × 1 334 polygons | 6.17 | 6.46 | 6.27 | — | — | — | — | 1 628 / — / 1 486 / — |

</details>

| | |
|---|---|
| **Result** | Ahead of both.  `spatial.relate` of 1 446 polygons against 1 334: 3.5 s, against 13.8 s for DuckDB and 10.9 s for PostGIS.  The DE-9IM matrices of the same pairs: 4.3 s on 2 threads, against 33.5 s for PostGIS `ST_Relate`. |
| **Memory** | 1.3 to 1.6 GB at the peak, against 0.2 to 0.3 GB. |
| **Not compared** | `spatial.locate` (0.5 % of points placed otherwise on a boundary), `spatial.intersection_area` and `spatial.area_shares` (GEOS refuses an invalid polygon of the data in both systems), `spatial.length_in` (10 lengths of 34 508 differ). |
| **Where the time goes** | A net advantage of SuperDB: the operators work on the tables of edges and bands that [spatial.prepare](super-sql/operators/geo_prepare.md) stores in the database.  The times include that preparation.  These operators stay on one thread: about the same time on 1, 2 and 14. |
| **For the Common uses** | Relating two whole layers (which parks cross a county limit, which zones share a border) is where the extension is fastest, on the operations compared here (`spatial.relate`, `spatial.de9im_staged`); the areas of intersection are not compared.  Plan about 2 GB of memory for layers of a few thousand polygons. |

### Predicates

Covers the [Predicates](super-sql/functions/st_predicates.md) (`spatial.intersects`, `spatial.contains`, `spatial.within`,
`spatial.covers`, `spatial.disjoint`…), [spatial.dwithin](super-sql/functions/st_measures.md#spatialdwithin), and `spatial.isclosed`,
`spatial.isempty` of the [Accessors](super-sql/functions/st_accessors.md).

7 operations. Against DuckDB (6): 0.39 s against 0.66 s, ratio 0.61, memory 2.35. Against PostGIS (7): 1.16 s against 1.05 s, ratio 1.22, memory 3.44.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.intersects`, point × polygon | 50 000 point × polygon pairs | 0.11 | 0.08 | 0.07 | 0.12 | 0.064 | 0.58 | 1.25 | 206 / 76 / 161 / 45 |
| `spatial.contains`, point × polygon | 50 000 point × polygon pairs | 0.10 | 0.07 | 0.06 | 0.12 | 0.064 | 0.50 | 1.09 | 204 / 75 / 166 / 45 |
| `spatial.within`, point × polygon | 50 000 point × polygon pairs | 0.10 | 0.07 | 0.07 | 0.12 | 0.060 | 0.58 | 1.17 | 203 / 74 / 168 / 52 |
| `spatial.covers`, point × polygon | 50 000 point × polygon pairs | 0.10 | 0.07 | 0.06 | 0.12 | 0.064 | 0.50 | 1.09 | 212 / 76 / 165 / 46 |
| `spatial.disjoint`, point × polygon | 50 000 point × polygon pairs | 0.10 | 0.07 | 0.07 | 0.12 | 0.063 | 0.58 | 1.11 | 208 / 76 / 165 / 45 |
| `spatial.dwithin`, point × polygon, 1 000 m | 50 000 point × polygon pairs | 0.99 | 0.75 | 0.51 | — | 0.709 | — | 1.06 | 381 / — / 225 / 49 |
| `spatial.isclosed`, `spatial.isempty` | 13 340 lines | 0.07 | 0.05 | 0.06 | 0.06 | 0.025 | 1.00 | 2.00 | 109 / 100 / 107 / 48 |

</details>

| | |
|---|---|
| **Result** | The 50 000 point × polygon pairs take 0.10 to 0.11 s on 1 thread, 0.07 to 0.08 s on 2 and 0.06 to 0.07 s on 14, without any stored bounding box: ahead of DuckDB (0.12 s), 1.1 to 1.25 times PostGIS (0.06 s).  `spatial.dwithin` at 1 000 m: 0.51 s on 14 threads, 0.75 s on 2, against 0.71 s for PostGIS. |
| **Where the time goes** | The library prepares each polygon once (a function of one argument, which the engine evaluates once per distinct value, patch 24): its edges are listed under the bands of rows they meet, and a point tests only the edges of its band, found by binary search (`search_sorted`, patch 25).  Since patch 31, the engine prepares the polygons on several threads, so the predicates gain from the threads again. |
| <a id="bbox"></a>**Stored box** | Not used in this campaign.  On 2026-12-24, with the box stored by [spatial.addbbox](super-sql/functions/st_bbox.md#the-stored-bounding-box), the same pairs took 0.08 s: the box answers a point outside it without walking the rings, and gains nothing for a point inside (here, 20 points of 50 000 are inside their polygon). |
| **For the Common uses** | Filtering pairs of a point and a polygon (stations in a park, stations outside a zone) is as fast as in DuckDB, whether the points are inside or outside.  For a whole layer of points against a whole layer of polygons, use [spatial.locate](super-sql/operators/geo_locate.md). |

### Neighbours and Clusters

Covers [spatial.knn](super-sql/operators/geo_knn.md), [spatial.dbscan](super-sql/operators/geo_dbscan.md) and the
[clusters](super-sql/operators/geo_cluster.md).

3 operations. Against PostGIS (2): 3.49 s against 5.89 s, ratio 0.59, memory 10.45.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.knn`, 8 nearest | 20 000 × 300 000 points | 2.15 | 1.68 | 1.47 | — | 2.96 | — | 0.57 | 883 / — / 886 / 87 |
| `spatial.knn_others`, 8 nearest | 300 000 points | 2.38 | 1.81 | 1.54 | — | 2.92 | — | 0.62 | 910 / — / 922 / 86 |
| `spatial.dbscan`, 300 m, 5 points | 300 000 points | 3.74 | 2.51 | 2.44 | — | — | — | — | 2 266 / — / 2 208 / — |

</details>

| | |
|---|---|
| **Result** | The 8 nearest of 300 000 points for 20 000 queries: 1.47 s on 14 threads and 1.68 s on 2, against 2.96 s for PostGIS with its GiST index (ratio 0.57; 0.62 for `spatial.knn_others`).  DuckDB was not compared. |
| **Not compared** | `spatial.dbscan`: it measures geodesic distances, the others planar ones. |
| **Memory** | About 0.9 GB at the peak, against 90 MB for PostGIS; 2.2 GB for `spatial.dbscan`. |
| **Where the time goes** | No persistent index: the candidates are built in each query, and that preparation is in the time.  PostGIS reads a GiST index built beforehand (0.9 s for all the layers, not counted). |
| **For the Common uses** | Nearest stations, clusters of restaurants: 1.5 to 2.5 s for hundreds of thousands of points.  Plan 1 to 2 GB of memory. |

### Measures

Covers the [Measures](super-sql/functions/st_measures.md), [Geodesy](super-sql/functions/geo_geodesy.md),
[Sphere Distance and Closest Point](super-sql/functions/st_closest.md),
[Comparing Two Geometries](super-sql/functions/st_compare.md), [Azimuth and Projection](super-sql/functions/st_azimuth.md),
[spatial.areas](super-sql/operators/geo_area.md), the [geo_* distance](super-sql/operators/geo_measures.md) operators,
the [Bounding Box](super-sql/functions/st_bbox.md) and `spatial.x`, `spatial.y`, `spatial.npoints` of the
[Accessors](super-sql/functions/st_accessors.md).

18 operations. Against DuckDB (9): 1.52 s against 3.45 s, ratio 0.58, memory 2.25. Against PostGIS (15): 4.23 s against 6.42 s, ratio 0.69, memory 2.08.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.areas` (operator, geodesic) | 13 340 multipolygons | 0.96 | 0.73 | 0.39 | 0.84 | 0.605 | 0.46 | 1.21 | 698 / 122 / 374 / 87 |
| `spatial.area` | 13 340 multipolygons | 0.57 | 0.38 | 0.29 | 0.85 | 0.564 | 0.34 | 0.67 | 479 / 126 / 217 / 83 |
| `spatial.perimeter` | 13 340 multipolygons | 0.87 | 0.55 | 0.24 | 0.84 | 0.506 | 0.29 | 1.09 | 451 / 126 / 211 / 95 |
| `spatial.length` | 13 340 lines | 0.55 | 0.36 | 0.20 | 0.49 | 0.337 | 0.41 | 1.07 | 305 / 101 / 125 / 81 |
| `spatial.npoints`, `spatial.numgeometries` | 13 340 multipolygons | 0.06 | 0.06 | 0.06 | 0.07 | 0.045 | 0.86 | 1.33 | 180 / 126 / 180 / 88 |
| `spatial.centroid` | 13 340 multipolygons | 0.16 | 0.12 | 0.09 | 0.09 | 0.055 | 1.00 | 2.18 | 339 / 126 / 202 / 81 |
| `spatial.envelope`, `spatial.xmin`, `spatial.ymax` | 13 340 multipolygons | 0.22 | 0.18 | 0.13 | — | — | — | — | 379 / — / 188 / — |
| `spatial.bbox` | 13 340 multipolygons | 0.13 | 0.10 | 0.08 | 0.11 | — | 0.73 | — | 287 / 130 / 189 / — |
| `spatial.point_on_surface` (operator) | 13 340 multipolygons | 0.30 | 0.21 | 0.14 | 0.09 | 0.067 | 1.56 | 3.13 | 379 / 152 / 211 / 75 |
| `spatial.x`, `spatial.y` | 1 M points | 0.02 | 0.03 | 0.03 | 0.07 | 0.145 | 0.43 | 0.21 | 43 / 146 / 28 / 31 |
| `spatial.distance`, point × polygon | 50 000 point × polygon pairs | 1.00 | 0.76 | 0.51 | — | — | — | — | 380 / — / 226 / — |
| `spatial.distancesphere`, point × point | 1 M points | 0.13 | 0.13 | 0.13 | — | 0.195 | — | 0.67 | 36 / — / 31 / 61 |
| `spatial.distancesphere`, point × ring | 50 000 point × line pairs | 0.31 | 0.19 | 0.18 | — | 1.19 | — | 0.16 | 233 / — / 107 / 51 |
| `spatial.azimuth`, `spatial.project` | 1 M points | 0.61 | 0.38 | 0.14 | — | 0.389 | — | 0.98 | 192 / — / 64 / 58 |
| `spatial.closestpoint` | 50 000 point × line pairs | 0.74 | 0.43 | 0.44 | — | 0.891 | — | 0.48 | 351 / — / 160 / 41 |
| `spatial.shortestline` | 50 000 point × line pairs | 0.74 | 0.45 | 0.57 | — | 0.867 | — | 0.52 | 432 / — / 178 / 50 |
| `spatial.maxdistance` | 50 000 point × polygon pairs | 0.05 | 0.04 | 0.04 | — | 0.272 | — | 0.15 | 108 / — / 89 / 46 |
| `spatial.hausdorffdistance` | 1 334 line pairs | 0.18 | 0.17 | 0.20 | — | 0.295 | — | 0.58 | 138 / — / 137 / 36 |

</details>

| | |
|---|---|
| **Result** | Against DuckDB on 14 threads: ahead on `spatial.area` (0.29 s against 0.85 s), `spatial.perimeter` (0.24 s against 0.84 s), `spatial.length`, `spatial.areas`, `spatial.bbox`, `spatial.npoints` and `spatial.x`, `spatial.y`; behind on `spatial.point_on_surface`.  Against PostGIS on 2 threads: ahead on `spatial.area`, `spatial.x`, `spatial.y` and on the distances (`spatial.closestpoint`, `spatial.shortestline`, `spatial.distancesphere`, `spatial.maxdistance`, `spatial.hausdorffdistance`), level on `spatial.areas`, `spatial.perimeter`, `spatial.length`, `spatial.npoints` and `spatial.azimuth`, behind on `spatial.centroid` and `spatial.point_on_surface`. |
| **Behind** | Against PostGIS, `spatial.centroid` (2.2 times) and `spatial.point_on_surface` (3.1 times; 1.6 times DuckDB). |
| **Projected coordinates** | A geometry with a coordinate beyond 360 is now measured in the plane, in the units of its coordinates, as PostGIS on `geometry`: the measures, `spatial.azimuth`, `spatial.project`, linear referencing, `spatial.segmentize`, and the operators `spatial.areas`, `spatial.near_boxes` and `spatial.point_distance` (see [Changes](changes.md#2026-12-25-stored-bounding-box-threads-generic-array-primitives-needs-the-experimental-engine)).  The layers of this bench are in longitude and latitude: their answers do not change. |
| **Where the time goes** | The work per position, written in SuperSQL, which the engine evaluates in fused passes (see [Engine](#engine)).  The threads help a layer of many rows (`spatial.perimeter` 0.87 s on 1 thread, 0.24 s on 14; the `spatial.areas` operator 0.73 s on 2 threads, 0.39 s on 14).  `spatial.point_on_surface` computes each row with one function: 0.21 s on 2 threads. |
| **For the Common uses** | Areas, lengths and perimeters of a whole layer of 13 340 multipolygons take about 0.25 s on 14 threads, three times faster than DuckDB.  Distances between a point and a ring, closest points and Hausdorff distances are faster than PostGIS. |

### Transformations

Covers [Projections](super-sql/functions/st_transform.md), [Affine, Grid and Clip](super-sql/functions/st_affine.md),
[Linear Referencing](super-sql/functions/st_linear_referencing.md), [Lines](super-sql/functions/st_lines.md),
[Hulls and Enclosing Shapes](super-sql/functions/st_hulls.md) and `spatial.expand` of the
[Bounding Box](super-sql/functions/st_bbox.md).

14 operations. Against DuckDB (6): 0.84 s against 0.90 s, ratio 1.00, memory 1.75. Against PostGIS (8): 1.89 s against 3.23 s, ratio 0.99, memory 2.21.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.transform` 4326 → 32198, points | 300 000 points | 0.04 | 0.04 | 0.04 | 0.09 | 0.069 | 0.44 | 0.58 | 39 / 104 / 31 / 87 |
| `spatial.transform` 4326 → 32198, polygons | 13 340 multipolygons | 0.25 | 0.22 | 0.18 | 0.42 | 0.167 | 0.43 | 1.32 | 528 / 210 / 433 / 108 |
| `spatial.translate` | 13 340 multipolygons | 0.22 | 0.20 | 0.23 | 0.11 | 0.061 | 2.09 | 3.28 | 461 / 189 / 336 / 93 |
| `spatial.rotate` | 13 340 multipolygons | 0.14 | 0.13 | 0.14 | 0.10 | 0.059 | 1.40 | 2.20 | 476 / 190 / 368 / 100 |
| `spatial.affine` | 13 340 multipolygons | 0.19 | 0.17 | 0.17 | 0.11 | 0.067 | 1.55 | 2.54 | 454 / 197 / 347 / 86 |
| `spatial.snaptogrid` 0.001 | 13 340 multipolygons | 1.09 | 0.84 | 0.72 | — | — | — | — | 614 / — / 420 / — |
| `spatial.expand` | 13 340 multipolygons | 0.10 | 0.08 | 0.08 | 0.07 | — | 1.14 | — | 283 / 129 / 183 / — |
| `spatial.clipbybox2d` | 13 340 multipolygons | 2.40 | 1.54 | 1.45 | — | — | — | — | 445 / — / 263 / — |
| `spatial.segmentize` 500 m | 1 334 multipolygons | 0.99 | 0.99 | 0.99 | — | — | — | — | 143 / — / 133 / — |
| `spatial.lineinterpolatepoint` | 13 340 lines | 0.58 | 0.39 | 0.22 | — | 0.914 | — | 0.43 | 317 / — / 129 / 83 |
| `spatial.linesubstring` | 13 340 lines | 0.65 | 0.46 | 0.28 | — | 1.22 | — | 0.38 | 359 / — / 178 / 84 |
| `spatial.linelocatepoint` | 50 000 point × line pairs | 0.37 | 0.28 | 0.30 | — | 0.679 | — | 0.41 | 211 / — / 132 / 58 |
| `spatial.convexhull` | 1 334 multipolygons | 5.47 | 3.62 | 4.19 | — | — | — | — | 710 / — / 691 / — |
| `spatial.orientedenvelope`, `spatial.minimumboundingcircle` | 1 334 multipolygons | 11.62 | 7.40 | 8.60 | — | — | — | — | 966 / — / 780 / — |

</details>

| | |
|---|---|
| **Result** | `spatial.transform` is ahead of DuckDB (0.18 s against 0.42 s for 13 340 multipolygons).  Linear referencing is ahead of PostGIS (0.38 to 0.43 of its time).  The affine functions are 1.4 to 2.1 times DuckDB and 2.2 to 3.3 times PostGIS. |
| **Not compared** | `spatial.snaptogrid`, `spatial.clipbybox2d`, `spatial.segmentize`, and the hulls (`spatial.convexhull` 5.5 s on 1 thread and 3.6 s on 2, `spatial.orientedenvelope` 11.6 s and 7.4 s, on the 1 334 municipalities). |
| **Where the time goes** | Writing the BSUP output takes a large share of the time (below).  The BSUP writer is an engine item (see [Work in Progress](#work-in-progress)). |
| **Share of BSUP writing** | Copying the output of the query alone (reading it, writing it as BSUP, starting the process) takes 36 to 68 % of the time of `spatial.translate`, `spatial.rotate` and `spatial.affine` on 14 threads, 25 % for `spatial.transform`, 10 % for `spatial.expand`, which writes little.  An upper bound: the copy includes reading and the start of the process. |
| **For the Common uses** | Reprojecting a layer is faster than in DuckDB.  Moving points along 13 340 lines takes 0.2 to 0.3 s on 14 threads. |

### Constructors and Accessors

Covers the [Accessors](super-sql/functions/st_accessors.md), the [Constructors](super-sql/functions/st_constructors.md),
the [Editors](super-sql/functions/st_editors.md) and [Collections and Extent](super-sql/functions/st_collections.md).

14 operations. Against DuckDB (13): 1.45 s against 1.20 s, ratio 0.96, memory 0.89. Against PostGIS (14): 1.55 s against 1.42 s, ratio 1.18, memory 2.50.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.point`, `spatial.makepoint` (from numbers) | 1 M points | 0.03 | 0.02 | 0.02 | 0.08 | 0.246 | 0.25 | 0.08 | 62 / 274 / 32 / 39 |
| `spatial.makeenvelope` (from numbers) | 1 M points | 0.15 | 0.08 | 0.05 | 0.09 | 0.281 | 0.56 | 0.28 | 100 / 397 / 78 / 34 |
| `spatial.makeline`, point and point | 1 M points | 0.10 | 0.06 | 0.05 | 0.08 | 0.167 | 0.62 | 0.36 | 62 / 270 / 49 / 42 |
| `spatial.collect_geom`, point and point | 1 M points | 0.10 | 0.06 | 0.05 | 0.09 | 0.228 | 0.56 | 0.26 | 66 / 292 / 46 / 41 |
| `spatial.makepolygon`, `spatial.polygon` | 13 340 lines | 0.20 | 0.20 | 0.21 | 0.09 | 0.064 | 2.33 | 3.12 | 399 / 181 / 388 / 64 |
| `spatial.collect_geom_array` by group | 13 340 multipolygons | 0.25 | 0.25 | 0.26 | 0.14 | 0.070 | 1.86 | 3.57 | 631 / 490 / 551 / 106 |
| `spatial.extent` by group | 13 340 multipolygons | 0.10 | 0.10 | 0.09 | 0.07 | 0.046 | 1.29 | 2.17 | 331 / 126 / 315 / 93 |
| `spatial.geometryn`, `spatial.exteriorring`, `spatial.numinteriorrings` | 13 340 multipolygons | 0.13 | 0.11 | 0.11 | 0.09 | 0.050 | 1.22 | 2.20 | 213 / 184 / 211 / 74 |
| `spatial.pointn`, `spatial.startpoint`, `spatial.endpoint` | 13 340 lines | 0.03 | 0.03 | 0.03 | 0.07 | 0.033 | 0.43 | 0.91 | 112 / 101 / 112 / 76 |
| `spatial.reverse_geom` | 13 340 multipolygons | 0.17 | 0.17 | 0.16 | 0.12 | 0.057 | 1.33 | 2.98 | 356 / 209 / 355 / 88 |
| `spatial.flipcoordinates`, `spatial.force2d` | 13 340 multipolygons | 0.21 | 0.18 | 0.17 | 0.11 | 0.063 | 1.55 | 2.86 | 411 / 209 / 324 / 86 |
| `spatial.multi` | 13 340 lines | 0.10 | 0.10 | 0.10 | 0.08 | 0.035 | 1.25 | 2.86 | 214 / 146 / 225 / 62 |
| `spatial.to_multipolygon` | 13 340 multipolygons | 0.16 | 0.15 | 0.15 | 0.09 | 0.045 | 1.67 | 3.33 | 302 / 186 / 302 / 100 |
| `spatial.geometrytype`, `spatial.dimension`, `spatial.srid` | 13 340 multipolygons | 0.04 | 0.04 | 0.04 | — | 0.036 | — | 1.11 | 149 / — / 149 / 73 |

</details>

| | |
|---|---|
| **Result** | Ahead of both on building geometries from numbers (1 million points in 0.02 s, against 0.08 s for DuckDB and 0.25 s for PostGIS; envelopes, lines, collections of two points), and on `spatial.pointn` against DuckDB.  Behind on the functions that write a new geometry of every row (`spatial.flipcoordinates`, `spatial.makepolygon`: 1.6 to 3.1 times) and on `spatial.collect_geom_array` by group.  `spatial.extent` by group reads the boxes without copying the positions: 0.10 s on 2 threads, 1.3 times DuckDB. |
| **Where the time goes** | Mostly writing the BSUP output.  Parsing the library is no longer a fixed cost that counts: 0.01 s for `st.spq`, 0.03 s for the whole library (unused declarations are pruned, see [Engine](#engine)); DuckDB pays 0.05 s to start and load `spatial`. |
| **Share of BSUP writing** | Copying the output of the query alone takes 68 to 90 % of the time of the functions that write geometries (21 to 41 MB of output: `spatial.reverse_geom`, `spatial.flipcoordinates`, `spatial.makepolygon`, `spatial.multi`…) on 14 threads, and 6 to 11 % of those that write little (`spatial.extent`, `spatial.geometrytype`).  An upper bound: the copy includes reading and the start of the process. |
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
| `geo-build.sh -polygons`, round trip | 114 polygons | 1.56 | 1.57 | 1.61 | — | — | — | — | 32 / — / 32 / — |
| `geo-build.sh -polygons`, round trip | 1 334 polygons | 5.52 | 5.41 | 5.40 | — | — | — | — | 222 / — / 223 / — |
| `geo-overlay.sh` intersection | 114 polygons × 476 cells | 2.28 | 2.18 | 2.21 | — | — | — | — | 75 / — / 76 / — |
| `geo-overlay.sh` union | 114 polygons × 476 cells | 1.57 | 1.52 | 1.62 | — | — | — | — | 75 / — / 76 / — |
| `geo-overlay.sh` intersection | 1 334 polygons × 432 cells | 11.70 | 11.32 | 11.65 | — | — | — | — | 400 / — / 412 / — |
| `geo-buffer.sh` 200 m | 114 polygons | 3.15 | 2.93 | 3.10 | — | — | — | — | 179 / — / 181 / — |
| `geo-makevalid.sh` | 114 polygons | 1.99 | 2.03 | 1.97 | — | — | — | — | 69 / — / 70 / — |
| `geo-subdivide.sh` 64 | 114 polygons | 10.84 | 10.84 | 10.52 | — | — | — | — | 71 / — / 68 / — |
| `geo-concavehull.sh` 0.3 | 114 polygons | 18.99 | 16.72 | 16.71 | — | — | — | — | 212 / — / 185 / — |

</details>

| | |
|---|---|
| **Not compared** | GEOS refuses an invalid polygon of the data (TopologyException) in DuckDB and PostGIS, or uses another algorithm (buffer, repair, subdivision, concave hull). |
| **Where the time goes** | These drivers run several queries in a row, each on one thread: the same time on 1, 2 and 14 threads. |
| **For the Common uses** | Overlaying the 1 334 municipalities with a grid of 432 cells: 12 s.  A layer of a hundred polygons: 1.5 to 3 s for an overlay, a buffer or a repair; 11 s for a subdivision and 17 s for a concave hull. |

### Preparation and Simplification

Covers [spatial.validate](super-sql/operators/geo_validate.md) (with `spatial.prepare_valid` and `spatial.valid_pairs`) and
[geo_simplify](super-sql/operators/geo_simplify.md) (the simplification of a coverage).

6 operations.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.prepare_valid`, `spatial.valid_pairs` | 1 334 multipolygons | 7.19 | 7.39 | 7.05 | — | — | — | — | 1 917 / — / 1 955 / — |
| `spatial.validate` | 1 334 multipolygons | 0.37 | 0.40 | 0.40 | — | — | — | — | 374 / — / 344 / — |
| `spatial.prepare_valid`, `spatial.valid_pairs` | 1 446 multipolygons | 9.24 | 9.34 | 9.04 | — | — | — | — | 1 263 / — / 1 255 / — |
| `spatial.validate` | 1 446 multipolygons | 0.27 | 0.27 | 0.27 | — | — | — | — | 261 / — / 265 / — |
| coverage simplification (`dp-poly.sh`), 0.001° | 114 polygons | 1.37 | 1.38 | 1.37 | — | — | — | — | 42 / — / 42 / — |
| coverage simplification (`dp-poly.sh`), 0.001° | 1 334 multipolygons | 4.99 | 4.75 | 4.79 | — | — | — | — | 213 / — / 204 / — |

</details>

| | |
|---|---|
| **Not compared** | `spatial.validate` has another definition of validity than `ST_IsValid`; the coverage simplification uses another algorithm than theirs. |
| **Where the time goes** | The preparation (`spatial.prepare_valid`, `spatial.valid_pairs`) holds most of the time and stays on one thread; the check itself is 0.3 to 0.4 s. |
| **For the Common uses** | Checking the 1 334 municipalities: 7 s and 2 GB of memory at the peak, once per layer.  Simplifying them as a coverage: 5 s. |

### GeoJSON and GeoJSONSeq (Reading and Writing)

Covers [spatial.geomfromgeojson](super-sql/functions/st_constructors.md#spatialgeomfromgeojson) on input and
[spatial.asgeojson](super-sql/functions/st_output.md) on output: a GeoJSON text held in a field, to a geometry and back.
A GeoJSON or GeoJSONSeq *file* is read by SuperDB's own JSON reader, with no parser in SuperSQL (see
[GeoJSONSeq](super-sql/preparer/formats.md#geojsonseq)); reading and writing a whole GeoJSONSeq file is
measured next (the row **GeoJSONSeq, whole file** below).

2 operations. Against DuckDB (2): 3.54 s against 0.45 s, ratio 5.82, memory 1.84. Against PostGIS (2): 3.91 s against 0.92 s, ratio 5.16, memory 4.72.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.asgeojson` | 13 340 multipolygons | 1.25 | 0.91 | 0.57 | 0.20 | 0.130 | 2.85 | 7.00 | 506 / 293 / 445 / 87 |
| `spatial.geomfromgeojson` | 13 340 GeoJSON texts | 2.97 | 3.00 | 2.97 | 0.25 | 0.790 | 11.88 | 3.80 | 435 / 223 / 435 / 100 |

</details>

| | |
|---|---|
| **Result** | Behind: `spatial.geomfromgeojson` 12 times DuckDB and 4 times PostGIS; `spatial.asgeojson` 3 and 7 times. |
| **Where the time goes** | `spatial.geomfromgeojson` parses the text in SuperSQL, row by row, and gains nothing from the threads (the same time on 1, 2 and 14).  For `spatial.asgeojson`, the LZ4 compression of the BSUP output, which holds large strings, dominates. |
| **For the Common uses** | A layer is read once from its GeoJSONSeq file and stored typed in BSUP (see [Queries on Typed Geometries](super-sql/typed-geometries.md)); the later queries never parse text again.  A whole layer of 13 340 multipolygons written as GeoJSON text takes 0.6 s, against 0.2 s for DuckDB. |
| **GeoJSONSeq, whole file** | measured next |

<a id="statistics"></a>
### Spatial Statistics

Covers every page of [Spatial Statistics](super-sql/statistiques/intro.md).  DuckDB and PostGIS have no equivalent of
these operators.  The SuperDB times of 13 operators, measured on 2026-12-26 on the same data as above:

13 operations.

<details>
<summary>Every operation of the family</summary>

| Operation | Data | SuperDB 1 thread (s) | 2 threads (s) | 14 threads (s) | DuckDB (s) | PostGIS (s) | ÷ DuckDB | ÷ PostGIS | Peak MB: SuperDB 14 / DuckDB / SuperDB 2 / PostGIS |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| `spatial.weights_contig` queen, `spatial.weights_row` | 1 334 multipolygons | 0.14 | 0.14 | 0.14 | — | — | — | — | 167 / — / 167 / — |
| `spatial.weights_knn` 6, `spatial.weights_row` | 300 000 points | 1.47 | 1.10 | 0.85 | — | — | — | — | 802 / — / 764 / — |
| `spatial.moran` | 1 334 multipolygons | 0.06 | 0.05 | 0.05 | — | — | — | — | 42 / — / 38 / — |
| `spatial.lisa` | 1 334 multipolygons | 0.08 | 0.08 | 0.08 | — | — | — | — | 50 / — / 45 / — |
| `spatial.gi_star` | 1 334 multipolygons | 0.06 | 0.07 | 0.07 | — | — | — | — | 37 / — / 33 / — |
| `spatial.geary` | 1 334 multipolygons | 0.05 | 0.05 | 0.05 | — | — | — | — | 46 / — / 43 / — |
| `spatial.moran`, 6 nearest | 300 000 points | 1.31 | 0.27 | 0.27 | — | — | — | — | 210 / — / 200 / — |
| `spatial.mean_center`, `spatial.std_ellipse` | 300 000 points | 0.42 | 0.40 | 0.40 | — | — | — | — | 213 / — / 211 / — |
| `spatial.kde_bandwidth` | 300 000 points | 0.27 | 0.28 | 0.28 | — | — | — | — | 155 / — / 155 / — |
| `spatial.hex_bin` 0.05 | 300 000 points | 0.50 | 0.38 | 0.28 | — | — | — | — | 358 / — / 405 / — |
| `spatial.square_grid` 0.01 | 114 polygons | 0.02 | 0.02 | 0.02 | — | — | — | — | 32 / — / 32 / — |
| `spatial.generatepoints` 20 | 1 334 multipolygons | 7.67 | 7.72 | 7.72 | — | — | — | — | 895 / — / 895 / — |
| `spatial.kest` | 300 000 points | 0.12 | 0.09 | 0.09 | — | — | — | — | 67 / — / 67 / — |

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
[superdb/super#7891](https://github.com/superdb/super/pull/7891).  The BSUP writer holds most of the gap that remains
on constructors, accessors and transformations.  Cycle 11 was the last campaign; the one figure still to come is the
whole-file measure of GeoJSONSeq.

## Method

### Machine and Engines

<a id="engine"></a>
| Item | Setting |
|---|---|
| Machine | one laptop, Apple M4 Max, 14 cores (10 performance, 4 efficiency), 36 GB of memory, macOS 27.3 |
| Load | shared with other work: the load average was recorded at each run; its median over the campaign was 6.1 (2.8 in cycle 9, 5.3 in cycle 10) |
| SuperDB | `superdb/super` at `4d8853bce`, with patches 1 to 52 of the public branch [`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine) (commit [`ec3c2faca`](https://github.com/gillesclement1/super/commit/ec3c2faca)), built with `--release`: the fixes proposed in [#7876](https://github.com/superdb/super/pull/7876) and [#7891](https://github.com/superdb/super/pull/7891); the engine items of [#7879](https://github.com/superdb/super/issues/7879) (`pack` and `unpack`, `map` with arguments, `reduce`, `range`, `values` and `where` on several threads, zone-map pruning through user functions, generic array primitives, pruning of unused library declarations, a BSUP writer that encodes column frames on several threads); then 24, a function of one argument evaluated once per distinct value; 25, `search_sorted`; 26, a lambda of arithmetic evaluated in one pass; 27, a fix of the type checker; 28, scopes in the semantic pass; 29, `unnest` gives its values a slice of rows at a time; 30, type lookup under the read lock; 31, the values of a function's memo evaluated on several threads; 32, `unnest` slices only long outputs; 33, a recursive function is not spread for its memo; 34, a recursion is spread one piece per thread; 35, the optimizer no longer lifts a filter past a `values` that computes its field with a function, so that field is no longer computed twice; 36, a fused lambda can give an array of fixed length; 37, an index that is a literal is read once; 38, the chunks of `map`'s function are put back together without a builder; 39, a number cast to its own type is itself; 40, `sum` adds each run of a group in a local; 41, a fused lambda can give a record of fixed fields; 42, math functions read a vector of `float64` as a slice; 43, lint and formatting, no change in behaviour; 44, a fused lambda calls math functions (`sin`, `cos`, `atan2`, `pow`…) and compares a path with a string; 45, a fused lambda goes through records, arrays and a recursion bounded by a literal; 46, a fused conditional computes each costly branch on the elements that take it; 47, `[unnest e | sort this]` sorts each array as a vector; 48, a sort by one key of numbers sorts by the prefixes alone; 49, a recursive function is evaluated once per distinct integer; 50, tests only; 51, `values` and `where` on several threads merge the vectors of one type of a dynamic value; 52, the optimizer keeps a `values` that calls a function ahead of an aggregate.  Threads are set with the environment variable `SUPER_THREADS` (1, 2, or 0 for one per core). |
| SuperDB threads | `SUPER_THREADS`: 1, 2 (the setting of a small production server), and 0, one per core (14) |
| Extension | the library of `main` at [`2e42873`](https://github.com/gillesclement1/superdb-spatial-extension/commit/2e42873), the same throughout the campaign |
| DuckDB | CLI 2.0.1, official macOS arm64 build, `spatial` extension; default settings (14 threads, memory limit 80 %), plus `geometry_always_xy = true` |
| PostGIS | PostgreSQL 19.0, PostGIS 3.7.0 (GEOS 3.15.1, PROJ 9.9.0), native arm64 image built as `postgis/postgis`, in a Docker container limited to 14 CPUs and 6 GB; the image's settings (`max_parallel_workers_per_gather` 2, `shared_buffers` 128 MB, `work_mem` 4 MB, `jit` off); GiST indexes on the layers of the joins and of the nearest neighbours |
| Stored bounding box | not used |
| Rounds | 3 runs of each operation on each system, median kept; DuckDB and PostGIS first, in alternating order, then SuperDB |

### What Each Comparison Measures

| | SuperDB | DuckDB | PostGIS |
|---|---|---|---|
| Operation | the function or operator of the extension | the equivalent `ST_*` function | the equivalent `ST_*` function |
| Data | the layers below, typed, in BSUP files | the same layers, exported with native geometries, in tables | the same layers, in `geometry(4326)` tables, with `geography` copies |
| Resources | 14 threads against DuckDB; 2 threads against PostGIS | 14 threads | at most 2 parallel workers and the leader process |
| Time measured | the whole `super` process: start-up, parsing of the library, reading the BSUP input, the query, writing the BSUP output; for the operators that need a preparation (`spatial.relate`, `spatial.knn`…), the preparation too | the whole CLI process, start-up and `LOAD spatial` included (0.05 s), output written to Parquet | the statement alone (`\timing` of `COPY (query) TO` a binary file of the server): connection, start-up and a cold read of the disk excluded |
| Memory | peak resident memory of the process | peak resident memory of the process | peak of the server process and its workers, sampled every 10 ms |

The time measured favours PostGIS: its statement runs on data already in shared memory, where SuperDB and DuckDB
start a process and read a file.  Loading the layers is not timed for any system.

**Same answers.**  On 2026-12-24, every output of DuckDB and PostGIS was read back and compared with SuperDB's, row by row: positions within 1e-9 degree (1e-8 for geodesic functions, 1e-6 m after `spatial.transform`), numbers within 1e-12 relative (1e-6 for geodesic measures), texts identical.  An operation with one differing row is not compared.  On 2026-12-26, SuperDB gives the same answers on 1, 2 and 14 threads, and the same answers as version 2.0 on every compared operation.  Seven drivers (build, overlay, buffer, repair, subdivision) differ from 2.0 in 1 to 27 rows, in the structure of the result; they are not compared with the others.

**Writing apart from computing.**  For the 14 operations whose result is a geometry (constructors and
transformations), the rows **Share of BSUP writing** compare the query with `super -f bsup` copying its output file
alone (same size, no computation), on 14 and 2 threads; the difference approaches the time of the computation.  The
other families write a number or a boolean per row, and their writing time is negligible.

**Ratios.**  The geometric mean, over the operations of a family that both systems ran with the same answers, of the
SuperDB time on 14 threads ÷ DuckDB's and on 2 threads ÷ PostGIS's.

**History apart.**  SuperDB against itself (1.x, 2.0, the successive cycles) is in the [log](#log) and in the
[benchmarks on GitHub](https://github.com/gillesclement1/superdb-spatial-extension/blob/main/BENCHMARKS.md).  The
ratios against DuckDB and PostGIS are never carried over from one campaign to the next: the three systems are
measured again in the same window each time.

| Campaign | Engine | Median load |
|---|---|---|
| cycle 9 | [`4474cbc51`](https://github.com/gillesclement1/super/commit/4474cbc51), patches 1 to 47 | 2.8 |
| cycle 10 | [`76bab2344`](https://github.com/gillesclement1/super/commit/76bab2344), patches 1 to 50 | 5.3 |
| cycle 11 | [`ec3c2faca`](https://github.com/gillesclement1/super/commit/ec3c2faca), patches 1 to 52 | 6.1 |

### Data

| Data | Rows |
|---|---|
| Municipalities of Québec | 1 334 multipolygons; ten times, 13 340 multipolygons, 3.1 million positions |
| Their outer rings | 1 334 or 13 340 lines; 1 334 pairs of consecutive rings |
| Points over Québec | 1 million, 300 000, and 20 000 queries for the nearest neighbours |
| Point × polygon and point × line pairs | 50 000, each point paired with one municipality by a code |
| A second polygon layer | 1 446 multipolygons, and 31 688 multilinestrings, against the 1 334 municipalities |
| Overlay and build | 114 polygons with a grid of 476 cells; 1 334 polygons with a grid of 432 cells |
| GeoJSON texts | 13 340 GeoJSON texts |

<a id="update"></a>
## Keeping This Page Up to Date

Cycle 11 is the last campaign.  If the systems are measured again, follow the method above, replace the two summary
tables and the folded tables, update the **Result** rows (a cause is written only when it is measured), add a line
to the [log](#log), and keep the anchors that the book links to (`#joins-and-relations`, `#predicates`,
`#neighbours-and-clusters`, `#measures`, `#transformations`, `#constructors-and-accessors`,
`#geojson-and-geojsonseq-reading-and-writing`, `#statistics`).  Reading and writing of formats other than GeoJSON
and GeoJSONSeq stay out of the comparison.  The scale and its colours are those of the
[summary](#summary-by-family) (classes in `theme/benchmarks.css`).

## Log

| Date | Change |
|---|---|
| 2026-12-26 | End of cycle 11, the last campaign: engine `spatial-engine` with patches 1 to 52 (`ec3c2faca`), library `2e42873`; the three systems measured the same day under a median load of 6.1.  Against DuckDB 0.84 (37 operations compared, ahead), against PostGIS 0.94 (50, level).  Neighbours and clusters 0.98 to 0.59 against PostGIS; measures 0.65 to 0.58 against DuckDB; predicates 0.69 to 0.61.  New section Method, by comparison.  The figures of earlier cycles quoted in the families are now in this log only. |
| 2026-12-26 | Reading and writing of formats other than GeoJSON and GeoJSONSeq left out of the comparison (convert them with `ogr2ogr`); the families Reading formats and Writing formats are replaced by GeoJSON and GeoJSONSeq (2 operations), and the totals are computed again without the others: 92 operations measured, 37 compared with DuckDB (ratio 0.90), 50 with PostGIS (1.01). |
| 2026-12-26 | End of cycle 9: engine `spatial-engine` with patches 1 to 47 (`4474cbc51`), library `main` (`6f7119a`, `spatial.areas` by `map` in one fused pass); DuckDB and PostGIS measured again just before SuperDB, same day, same machine.  Measures 0.65 against DuckDB and 0.73 against PostGIS (`spatial.area` 0.67 s to 0.54 s on 1 thread).  The time of `spatial.azimuth` is bimodal from one run to the next: 0.14 or 0.56 s on 14 threads, with the engine of cycle 8 as with this one; its 0.58 s in this campaign is therefore not a regression. |
| 2026-12-26 | End of cycle 8: engine `spatial-engine` with patches 1 to 42 (`49fde1b4a`), library `main` (`655ea4f`); DuckDB and PostGIS measured again just before SuperDB, same day, same machine.  The PostGIS ratios of this line come from that new measure of PostGIS: constructors and accessors go from 1.18 to 1.26 although SuperDB did not slow down (an A/B run of patches 35 and 42 agrees within 1 ms).  Measures ahead of both (0.67 against DuckDB, 0.72 against PostGIS) with patches 36 to 42. |
| 2026-12-26 | End of cycle 7: engine `spatial-engine` with patches 1 to 35 (`08adb69da`), library `main` (`1778d8a`); DuckDB and PostGIS: the times of the same day as the line below.  `spatial.point_on_surface` computes each row with one function (0.55 s to 0.24 s on 2 threads, no limit of 4 096 crossings per polygon); `spatial.extent` reads the boxes with `spatial._gt_box` (0.18 s to 0.10 s); patch 34 fixes `spatial.extent` under patch 33; patch 35 stops a field computed by a function from being computed twice. |
| 2026-12-26 | End of cycle 6: SuperDB, DuckDB and PostGIS measured the same day, on the same machine; engine `spatial-engine` with patches 1 to 33 (`0ab5c91ee`), library `main` (`6010b8c`).  Patch 32 fixes the setback of the nearest neighbours (ratio 1.07 against PostGIS); patch 33 fixes the `spatial.areas` operator on 14 threads; the planar rule beyond 360 now covers directions, linear referencing, `spatial.segmentize` and the measure operators. |
| 2026-12-26 | Interim update, SuperDB only: engine `spatial-engine` with patches 1 to 31 (`4abd2a244`), library `main` (`31a3655`); DuckDB and PostGIS still from 2026-12-24, to be measured again the same day at the end of the cycle.  Predicates ahead of DuckDB; a setback on the nearest neighbours (patch 29, fixed by patch 32 after the campaign); measures on projected coordinates now planar. |
| 2026-12-25 | SuperDB measured again: engine with the 27 patches of `spatial-engine` (`a2e40ec2f`), library `main` (`891f060`); DuckDB and PostGIS from 2026-12-24.  New family Preparation and simplification; SuperDB times of 13 statistics operators; share of BSUP writing for constructors, accessors and transformations. |
| 2026-12-25 | The yellow colour now covers the ratios from 0.9 to 1.5 (close); red starts above 1.5. |
| 2026-12-25 | Colours on the SuperDB times of the summary tables.  Earlier single measures removed: their figures are now on the pages of the functions, or replaced by the families. |
| 2026-12-25 | Page rebuilt by family, against DuckDB and PostGIS (campaign of 2026-12-24: engine `4d8853bce` + 20 patches, library `161e1d0`). |
| 2026-12-23 | Version 2.0 against 1.x, and a first comparison with DuckDB and PostGIS (engine `4d8853b`, library 2.0.0). |
| 2026-12-22 | Spatial statistics against R. |
