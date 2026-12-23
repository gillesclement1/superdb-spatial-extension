# geo_knn

*Operators*

Nearest neighbours: the N points of a layer nearest to each point, exact, on the WGS 84 ellipsoid

## Synopsis

```
geo_prepare_knn
geo_knn <layer>, <N>
geo_knn_others <layer>, <N>
```
```
geo_prepare_knn   input:  {layer: string, tid: any, lon: float64, lat: float64}
                  output: rows of the tables geo_knn_points and geo_knn_counts (to load)
geo_knn           input:  {pid: any, lon: float64, lat: float64}
                  output: {pid, tid, rang: int64, d: float64}    (N rows per point)
```

Library: `geo-knn.spq` (with `geo-types.spq`, `geo.spq`).  Equivalent in PostGIS: `ORDER BY geom <-> point LIMIT N` over a GiST
index (KNN), or a `LATERAL` join for every point.

## Description

`geo_prepare_knn` puts every point of a layer in its cell of geo.spq's grid at each of the 16 levels (cells of 32°
down to about 0.001°), and counts the points of each cell.  The two tables are shared by all layers (each row carries
its layer); create them once, sorted by `key`.

`geo_knn <layer>, <N>` gives, for each input point, the `<N>` points of the layer nearest to it (1 ≤ N ≤ 100):
`rang` 1 is the nearest, `d` the geodesic distance in metres (`geo_geodesic`), ties broken by `tid`.  A layer
of fewer than N points gives them all.  `geo_knn_others` is for the points of the layer itself (`pid` = `tid`):
a point is not its own neighbour.

Two passes, no loop:
1. for each point, the finest level whose block of 3 × 3 cells around it holds at least N points (from the counts);
   the N-th distance among them bounds the distance of the true N-th neighbour;
2. the points of the block at the finest level whose cells hold the disk of that radius: every point nearer than
   the bound is there, and their distances, sorted, give the N nearest.

When even the coarsest block (3 × 3 cells of 32°, 96° wide) holds fewer than N points, or is too small for the
disk, every point of the layer is a candidate: a sparse layer, or a point far from the layer, costs more but still
gets its N nearest.

The result is exact, not approximate: the tests compare it with all the pairs.

## Examples

---

```mdtest-input lieux.json
{"tid":1,"nom":"Château Frontenac","lon":-71.2056,"lat":46.8118}
{"tid":2,"nom":"Parlement","lon":-71.2141,"lat":46.8087}
{"tid":3,"nom":"Gare du Palais","lon":-71.2140,"lat":46.8173}
{"tid":4,"nom":"Musée des beaux-arts","lon":-71.2245,"lat":46.8008}
{"tid":5,"nom":"Université Laval","lon":-71.2757,"lat":46.7818}
{"tid":6,"nom":"Aéroport","lon":-71.3933,"lat":46.7911}
```
```mdtest-input ecoles.json
{"pid":1,"lon":-71.2100,"lat":46.8130}
{"pid":2,"lon":-71.3000,"lat":46.7800}
```

Create a database and prepare the places as layer `lieux`:

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_knn_points" "key geo_knn_counts" "tid lieux" "pid ecoles"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use lieux ~/lieux.json
super db -attach ~/lake load -q -use ecoles ~/ecoles.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from lieux | values {layer:'lieux', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake -s -c "from geo_knn_counts | count()"
```
```mdtest-output
50
```

`geo_knn_points` holds 96 rows, one per place and level (6 × 16); the 50 counts are the cells holding at least one
place, fewer than 96 because nearby places share their cells at the coarser levels.

---

The two places nearest to each school, with the distance in metres:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from ecoles | geo_knn 'lieux', 2 | values {pid, tid, rang, d:round(d)}"
```
```mdtest-output
{pid:1,tid:1,rang:1,d:361.}
{pid:1,tid:3,rang:2,d:567.}
{pid:2,tid:5,rang:1,d:1866.}
{pid:2,tid:4,rang:2,d:6211.}
```

The distances agree with PROJ's `geod` to the metre (361.3, 567.2, 1 866.5 and 6 211.1 m).  There is no maximum
distance: each school gets its N rows however far the places are, so filter on `d` to keep only near ones.

---

The nearest other place to each place:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from lieux | values {pid:tid, lon, lat} | geo_knn_others 'lieux', 1 | values {pid, tid, d:round(d)}"
```
```mdtest-output
{pid:1,tid:2,d:735.}
{pid:2,tid:1,d:735.}
{pid:3,tid:1,d:886.}
{pid:4,tid:2,d:1184.}
{pid:5,tid:4,d:4443.}
{pid:6,tid:5,d:9039.}
```

The relation is not mutual: the Parliament (2) is the nearest place to the museum (4), but its own nearest is the
Château (1).  Being the nearest says nothing about being near: the airport's nearest place is 9 km away.
