# geo_dbscan, geo_cluster_within

*Operators*

Clusters of density (DBSCAN) and groups of points linked within a distance

## Synopsis

```
geo_dbscan <layer>, <eps>, <minpts>
geo_cluster_within <layer>, <eps>
```
```
input:   {pid: any, lon: float64, lat: float64}     (points of the layer: pid is their tid; all of it or a part)
output:  {pid, cluster, core: bool}                  (cluster null: noise)
```

Library: `geo-knn.spq` (with `geo-types.spq`, `geo.spq`); the layer is prepared by [geo_prepare_knn](geo_knn.md).  Equivalents in
PostGIS: `ST_ClusterDBSCAN(geom, eps, minpoints) OVER ()` and `ST_ClusterWithin`.

## Description

Two points are **neighbours** when they are within `<eps>` metres of each other (geodesic distance).  A point is a
**core** when it has at least `<minpts>` points within `<eps>`, itself included.  Cores that are neighbours, from one
to the next, make a **cluster**; a point that is not a core joins the cluster of a core neighbour (the smallest
cluster number when it has several), and a point near no core is **noise** (`cluster` null).  `cluster` is the
smallest `pid` among the cluster's cores, so the numbers do not depend on the order of the input.

`geo_cluster_within <layer>, <eps>` is DBSCAN with `<minpts>` 1: every point is a core, and the clusters are the
groups of points linked by neighbours within `<eps>`.

Only the points given count: a point of the layer left out of the input is not a neighbour, so a filter (one
category of places, one region) gives the clusters of that part alone.

**Method, without a loop.**  The neighbours come from the cells of `geo_knn_points` (the block of cells around each
point at the level of `<eps>`).  The clusters are the connected components of the cores, found by 10 rounds of
message passing: each core sends its number to its neighbours and keeps the smallest it receives; a core whose
number went down passes it on to the core whose number it had (*hooking*: whole trees join, not only neighbours);
and twice, each core takes the number of the core whose number it has (*pointer jumping*).  The distance a number
travels doubles at each round, so 10 rounds join chains of thousands of points (8 were enough for 62 253 lakes at
2 km, and for a chain of 3 000 points 100 m apart, numbered at random).  A last pass checks that no number changes
any more; otherwise the rows of the points concerned are errors (`not converged`), never a wrong cluster.

Memory grows with the number of points and of rounds (see [Benchmarks](../../benchmarks.md#geo_dbscan)).

`validation/knn/validate.sh` compares the clusters with DBSCAN computed on all the pairs, for 3 000 points (all of
them and one in three, `<eps>` 1.5 and 20 km, `<minpts>` 1 and 4).

Differences from PostGIS:
- `<eps>` is in metres, geodesic; `ST_ClusterDBSCAN` works on `geometry`, so its `eps` is in the units of the
  coordinates (degrees for longitude and latitude);
- `cluster` is the smallest `pid` of the cluster's cores, not a number from 0 in the order of the rows;
- a point that is not a core and is near the cores of several clusters always joins the one with the smallest
  number.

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

Create a database and prepare the places as layer `lieux`:

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_knn_points" "key geo_knn_counts" "tid lieux"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use lieux ~/lieux.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from lieux | values {layer:'lieux', tid, lon, lat} | geo_prepare_knn"
```
```mdtest-output
```

---

At least 3 places within 1.2 km: the Château, the Parliament and the station are cores (each has the two others
within 1.2 km); the museum, 1.2 km from the Parliament only, joins their cluster without being a core; the university
and the airport are noise:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from lieux | values {pid:tid, lon, lat} | geo_dbscan 'lieux', 1200, 3 | sort pid"
```
```mdtest-output
{pid:1,cluster:1,core:true}
{pid:2,cluster:1,core:true}
{pid:3,cluster:1,core:true}
{pid:4,cluster:1,core:false}
{pid:5,cluster:null,core:false}
{pid:6,cluster:null,core:false}
```

The museum joins by 16 m (1 184 m from the Parliament): with `<eps>` 1 150 it is noise, and the three cores stay a
cluster.  Leave the Parliament out of the input (`where tid != 2`) and every place is noise: the Château and the station
have only each other within 1.2 km.

---

Linked within 5 km: the university is 4.4 km from the museum, the airport 9 km from the university:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from lieux | values {pid:tid, lon, lat} | geo_cluster_within 'lieux', 5000 | sort pid"
```
```mdtest-output
{pid:1,cluster:1,core:true}
{pid:2,cluster:1,core:true}
{pid:3,cluster:1,core:true}
{pid:4,cluster:1,core:true}
{pid:5,cluster:1,core:true}
{pid:6,cluster:6,core:true}
```

The links chain: the Château and the university, 6.3 km apart, share a cluster through the museum, so the width of a
cluster is not bounded by `<eps>`.  The airport, alone, gets its own `pid` as its number.
