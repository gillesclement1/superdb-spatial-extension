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

The rows come sorted by `pid`, whatever the number of threads (`SUPER_THREADS`).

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

Memory grows with the number of points and of rounds: about 3 KB a point a round (1.2 GB for 15 000 restaurants at
300 m; see also [Benchmarks](../../benchmarks.md#neighbours-and-clusters)).

`validation/knn/validate.sh` compares the clusters with DBSCAN computed on all the pairs, for 3 000 points (all of
them and one in three, `<eps>` 1.5 and 20 km, `<minpts>` 1 and 4).

The points are in longitude and latitude: a point whose `lon` is not within [-180, 180] or whose `lat` is not
within [-90, 90], such as projected coordinates in metres, is an error that names its row (convert them first with
[st_transform](../functions/st_transform.md)).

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

## Common uses

*Speed at scale: [Neighbours and clusters](../../benchmarks.md#neighbours-and-clusters) in Benchmarks.*

![Map of Québec City and Lévis: 1,409 shops of OpenStreetMap, 584 of them in 22 clusters found by DBSCAN (200 m, 10 shops), drawn as convex hulls; the largest, 113 shops, in Saint-Jean-Baptiste and Montcalm on the upper town, then the old town (74), Saint-Roch (44) and Limoilou (41)](../../images/maps/shops-dbscan-quebec-city.svg)

<small>Data: © OpenStreetMap contributors, Open Database License (ODbL) 1.0 (https://www.openstreetmap.org/copyright), via the Overpass API. Accessed 2026-12-25. Modified: shops counted per hexagon of 0.01 km² only.</small><br>
<small>Boundaries: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small><br>
<small>Hydrography: Géobase du réseau hydrographique du Québec (GRHQ), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small>

The shopping areas of Québec City, without choosing their number: with at least 10 shops within 200 m for a core,
DBSCAN finds 22 clusters, which hold 584 of the 1,409 shops; the other 825 are noise, shops along the streets.  The
largest, 113 shops, covers Saint-Jean-Baptiste and Montcalm on the upper town; the old town (74), Saint-Roch (44)
and Limoilou (41) follow, all within 2 km, then the shopping centres of Lebourgneuf (35) and Sainte-Foy (27).
`data/` holds counts only (no position of a shop): each shop is placed at the centre of its hexagon of 0.01 km²
(about 60 m across), one point per shop, so several shops share a point.  The query of the map, on the extract:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I st.spq -I st-extra.spq -I geo-hex.spq -o ~/shops.bsup -c "sort c, r | unnest k:=_st_range(n) with c, r
  | values geo_hex_center(c, r, 0.01) | aggregate a:=collect(this) | unnest i:=_st_range(len(a)) with a | values {tid:i + 1, lon:a[i][0], lat:a[i][1]}" ../../../../data/osm/quebec-city-shops-hex.jsonl
super db init -q ~/slake
for t in "key geo_knn_points" "key geo_knn_counts" "tid shops"; do super db -attach ~/slake create -q -orderby $t; done
super db -attach ~/slake load -q -use shops ~/shops.bsup
super db -attach ~/slake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from shops | values {layer:'shops', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/slake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from shops | values {pid:tid, lon, lat} | geo_dbscan 'shops', 200, 10
  | aggregate shops:=count() by cluster | sort -r shops | head 6"
```
```mdtest-output
{cluster:null,shops:825}
{cluster:890,shops:113}
{cluster:1125,shops:74}
{cluster:943,shops:44}
{cluster:895,shops:41}
{cluster:514,shops:35}
```

The first row is the noise.  The map is drawn by [`scripts/maps/dbscan-shops.sh`](../../scripts/maps/dbscan-shops.sh)
(`sh doc/book-spatial/src/scripts/maps/dbscan-shops.sh data map.svg` at the root of the repository), which also draws
each cluster as the convex hull of its shops (`st_convexhull`), from the extract that
[`scripts/maps/fetch-patterns.sh`](../../scripts/maps/fetch-patterns.sh) writes to `data/`.

Use DBSCAN to find groups of points without choosing their number: a point with at least `minpts` points
within `eps` metres is a core point, and the points within reach of a core point join its cluster; the others are
noise (`cluster` null).  `geo_cluster_within` is the simpler rule: points chained by gaps of at most `eps`.

Made-up points in Québec City: 20 contaminated sites, 12 of them grouped around the old industrial area of
Saint-Roch, and 20 other buildings:

```mdtest-input sites.json
{"tid":1,"kind":"site","lon":-71.2271,"lat":46.8122}
{"tid":2,"kind":"site","lon":-71.2232,"lat":46.8116}
{"tid":3,"kind":"site","lon":-71.2246,"lat":46.8139}
{"tid":4,"kind":"site","lon":-71.2303,"lat":46.8151}
{"tid":5,"kind":"site","lon":-71.2306,"lat":46.8145}
{"tid":6,"kind":"site","lon":-71.2302,"lat":46.8117}
{"tid":7,"kind":"site","lon":-71.2259,"lat":46.8176}
{"tid":8,"kind":"site","lon":-71.2295,"lat":46.8128}
{"tid":9,"kind":"site","lon":-71.2235,"lat":46.8186}
{"tid":10,"kind":"site","lon":-71.2241,"lat":46.8142}
{"tid":11,"kind":"site","lon":-71.2193,"lat":46.8114}
{"tid":12,"kind":"site","lon":-71.2207,"lat":46.8133}
{"tid":13,"kind":"site","lon":-71.2784,"lat":46.7718}
{"tid":14,"kind":"site","lon":-71.2537,"lat":46.8416}
{"tid":15,"kind":"site","lon":-71.2729,"lat":46.8182}
{"tid":16,"kind":"site","lon":-71.2042,"lat":46.7972}
{"tid":17,"kind":"site","lon":-71.2178,"lat":46.7663}
{"tid":18,"kind":"site","lon":-71.2911,"lat":46.7806}
{"tid":19,"kind":"site","lon":-71.1979,"lat":46.8028}
{"tid":20,"kind":"site","lon":-71.2529,"lat":46.8186}
{"tid":21,"kind":"building","lon":-71.232,"lat":46.79}
{"tid":22,"kind":"building","lon":-71.1808,"lat":46.8299}
{"tid":23,"kind":"building","lon":-71.2634,"lat":46.8174}
{"tid":24,"kind":"building","lon":-71.2212,"lat":46.8475}
{"tid":25,"kind":"building","lon":-71.1906,"lat":46.7888}
{"tid":26,"kind":"building","lon":-71.153,"lat":46.7718}
{"tid":27,"kind":"building","lon":-71.2373,"lat":46.8357}
{"tid":28,"kind":"building","lon":-71.2772,"lat":46.8089}
{"tid":29,"kind":"building","lon":-71.2941,"lat":46.8268}
{"tid":30,"kind":"building","lon":-71.1853,"lat":46.8173}
{"tid":31,"kind":"building","lon":-71.1687,"lat":46.7914}
{"tid":32,"kind":"building","lon":-71.1957,"lat":46.8194}
{"tid":33,"kind":"building","lon":-71.213,"lat":46.8056}
{"tid":34,"kind":"building","lon":-71.174,"lat":46.8545}
{"tid":35,"kind":"building","lon":-71.2289,"lat":46.8264}
{"tid":36,"kind":"building","lon":-71.2909,"lat":46.8301}
{"tid":37,"kind":"building","lon":-71.2029,"lat":46.8593}
{"tid":38,"kind":"building","lon":-71.1767,"lat":46.7885}
{"tid":39,"kind":"building","lon":-71.2421,"lat":46.8269}
{"tid":40,"kind":"building","lon":-71.2966,"lat":46.8062}
```
```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby tid sites
super db -attach ~/lake load -q -use sites ~/sites.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from sites | where kind == 'site' | values {layer:'sites', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/lake -s -c "from sites | where kind == 'site' | count()"
```
```mdtest-output
20
```

---

**Hot spots of contaminated sites as clusters**: at least 4 sites within 500 m of each other:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from sites | where kind == 'site' | values {pid:tid, lon, lat} | geo_dbscan 'sites', 500, 4 | aggregate n:=count(), core:=sum(core ? 1 : 0) by cluster | sort cluster"
```
```mdtest-output
{cluster:1,n:12,core:11}
{cluster:null,n:8,core:0}
```

One cluster, in Saint-Roch; the null cluster is the noise, the scattered sites.

---

**Sites chained by gaps of at most 1 km**, each group with its size, the largest first:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -s -c "from sites | where kind == 'site' | values {pid:tid, lon, lat} | geo_cluster_within 'sites', 1000 | aggregate n:=count() by cluster | sort -r n | head 3"
```
```mdtest-output
{cluster:1,n:12}
{cluster:16,n:2}
{cluster:13,n:1}
```
