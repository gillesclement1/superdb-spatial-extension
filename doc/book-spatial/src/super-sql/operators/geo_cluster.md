# geo_components, geo_cluster_intersecting, geo-kmeans.sh

*Operators and a multi-step operation*

connected components, clusters of intersecting polygons, and k-means

## Synopsis

```
geo_components                       input {pid, nb: [pid]}        output {pid, cluster}
geo_cluster_intersecting <layer>     (no input)                    output {pid, cluster}
sh scripts/geo-kmeans.sh K INPUT OUTPUT                            input {pid, x, y}   output {pid, x, y, c}
```

Library: `geo-cluster.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq` and `geo-knn.spq`).  PostGIS equivalents:
`ST_ClusterIntersectingWin(geom) OVER ()` (the groups of the aggregate `ST_ClusterIntersecting`) and
`ST_ClusterKMeans(geom, k) OVER ()`.  For clusters of density, see [geo_dbscan](geo_dbscan.md).

## geo_components

*Operator*

The connected components of a graph given as rows `{pid, nb}`: `nb` lists the `pid` linked to `pid`, in either
direction (a link given once is enough), and may be empty.  `cluster` is the smallest `pid` of the component.  The
rounds are [geo_dbscan](geo_dbscan.md)'s (message passing, hooking, pointer jumping, 10 rounds); a row whose number
would still change after them is an error ("geo_components: not converged after 10 rounds").

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I geo-cluster.spq -s -c "values {pid:1,nb:[2]}, {pid:2,nb:[]}, {pid:3,nb:[4]}, {pid:4,nb:[5]}, {pid:5,nb:[]}, {pid:9,nb:[]} | geo_components | sort pid"
```
```mdtest-output
{pid:1,cluster:1}
{pid:2,cluster:1}
{pid:3,cluster:3}
{pid:4,cluster:3}
{pid:5,cluster:3}
{pid:9,cluster:9}
```

5 joins cluster 3 although each link is given once, one way.  A `pid` named only in a list still gets its row (the rows
of 2 and 5 could be left out); only an isolated point such as 9 needs a row of its own, with an empty `nb`.

## geo_cluster_intersecting

*Operator*

The polygons of a layer that intersect, from one to the next, form a cluster; `pid` is the polygon's `fid`,
`cluster` the smallest `fid` of its cluster, and a polygon that meets no other is alone in its own.  The layer is
prepared with [geo_prepare](geo_prepare.md), and its contacts with itself loaded into `geo_contacts`
(`geo_contacts L, L`); the pairs whose boxes meet go through [geo_relate](geo_relate.md), then `geo_components`.
Polygons only, as `geo_relate`.  Against GEOS (`ST_Intersects` on every pair, then the components), on 300 random
polygons (202 clusters): the same clusters.

```mdtest-input blobs.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.85],[-71.1,46.85],[-71.1,46.95],[-71.2,46.95],[-71.2,46.85]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.12,46.9],[-71.0,46.9],[-71.0,47.0],[-71.12,47.0],[-71.12,46.9]]]]}}
{"fid":4,"geometry":{"type":"MultiPolygon","coordinates":[[[[-70.8,46.8],[-70.7,46.8],[-70.7,46.9],[-70.8,46.9],[-70.8,46.8]]]]}}
{"fid":5,"geometry":{"type":"MultiPolygon","coordinates":[[[[-70.78,46.82],[-70.76,46.82],[-70.76,46.84],[-70.78,46.84],[-70.78,46.82]]]]}}
```

Squares 1 and 2 touch along a side, 2 and 3 overlap; 5 lies inside 4:

```mdtest-command dir=lib
super db init -q ~/lake
for t in "fid geo_rings" "eid geo_edges" "key geo_cells" "key geo_bands" "fid geo_boxes" "a geo_contacts" "fid blobs"; do
  super db -attach ~/lake create -q -orderby $t
done
super db -attach ~/lake load -q -use blobs ~/blobs.json
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "from blobs | values {layer:'b', fid, geometry} | geo_prepare"
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "geo_contacts 'b', 'b' | load geo_contacts"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I geo-cluster.spq -s -c "geo_cluster_intersecting 'b' | sort pid"
```
```mdtest-output
{pid:1,cluster:1}
{pid:2,cluster:1}
{pid:3,cluster:1}
{pid:4,cluster:4}
{pid:5,cluster:4}
```

Squares 1 and 3 do not meet (3 starts at -71.12°, east of square 1's side at -71.2°), yet they share cluster 1 through
2: as with [geo_cluster_within](geo_dbscan.md), the clusters chain.  Touching along a side is enough to join, as with
`ST_Intersects`.

## geo-kmeans.sh

*Multi-step operation*

```
sh scripts/geo-kmeans.sh K INPUT OUTPUT
input:   points {pid, x, y}
output:  BSUP {pid, x, y, c}         (c from 0 to K - 1)
```

k-means, planar on the coordinates given, as PostGIS on `geometry`: in longitude and latitude a degree of longitude
counts as much as a degree of latitude; for distances in metres, project first (for instance
[st_transform](../functions/st_transform.md) to Québec Lambert, `32198`; other projections will be added
progressively, see [Supported Projections](../functions/st_transform.md#supported-projections)).  For polygons, take a point per polygon
(`st_centroid`, `st_pointonsurface`).

**Method.**  The seeds by farthest-first traversal: the first is the point farthest from the centroid, each next one
the point farthest from the seeds already chosen (ties to the smaller `pid`), 8 seeds a pass.  Then Lloyd's
algorithm: each centre is the mean of its points, each point joins the nearest centre (ties to the smaller
cluster), 10 rounds a pass, until no point changes cluster.  The clusters are numbered in the order of their seeds; a
cluster left empty disappears.  PostGIS seeds differently, so its numbers, and on rare data its local optimum, can
differ.  Against the same algorithm in Python on 4532 points in 9 groups with K = 8: the same clusters, and the
same inertia (sum of the squared distances to the centres) as the best of 20 random starts.

```mdtest-command dir=lib
echo '{pid:1,x:0,y:0} {pid:2,x:0.1,y:0} {pid:3,x:5,y:5} {pid:4,x:5.2,y:5} {pid:5,x:10,y:0} {pid:6,x:10,y:0.3}' > ~/pts.sup
sh ../scripts/geo-kmeans.sh 3 ~/pts.sup ~/k.bsup
super -s -c "values {pid, c} | sort pid" ~/k.bsup
```
```mdtest-output
{pid:1,c:0}
{pid:2,c:0}
{pid:3,c:2}
{pid:4,c:2}
{pid:5,c:1}
{pid:6,c:1}
```

Cluster 0 holds point 1, the farthest from the centroid (5.05, 1.72) and so the first seed; cluster 1 the pair at
x = 10, seeded next.  The numbers follow the seeds, not position or size, so they can change when the data change:
compare two runs by their members, not their numbers.

## Common uses

*Speed at scale: [Neighbours and clusters](../../benchmarks.md#neighbours-and-clusters) in Benchmarks.*

Group things that touch or are linked: wetlands that form one complex, lakes joined by rivers, stations
grouped into service areas.

```mdtest-input milieux.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.40,46.90],[-71.38,46.90],[-71.38,46.91],[-71.40,46.91],[-71.40,46.90]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.38,46.905],[-71.36,46.905],[-71.36,46.92],[-71.38,46.92],[-71.38,46.905]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.37,46.915],[-71.35,46.915],[-71.35,46.93],[-71.37,46.93],[-71.37,46.915]]]]}}
{"fid":4,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.30,46.95],[-71.28,46.95],[-71.28,46.96],[-71.30,46.96],[-71.30,46.95]]]]}}
```
```mdtest-input bornes.json
{"tid":1,"lon":-71.29,"lat":46.81}
{"tid":2,"lon":-71.23,"lat":46.82}
{"tid":3,"lon":-71.21,"lat":46.84}
{"tid":4,"lon":-71.33,"lat":46.78}
{"tid":5,"lon":-71.25,"lat":46.86}
{"tid":6,"lon":-71.18,"lat":46.80}
{"tid":7,"lon":-71.17,"lat":46.76}
{"tid":8,"lon":-71.24,"lat":46.74}
```

---

**Which lakes form one network?**  Each lake lists the lakes its outlet flows into (`nb`); `geo_components` gives each network the smallest id:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I geo-cluster.spq -s -c "
  values {pid:'Lac Delage', nb:['Lac Saint-Charles']}, {pid:'Lac Saint-Charles', nb:[]}, {pid:'Lac-Beauport', nb:[]}, {pid:'Lac Bonhomme', nb:['Lac-Beauport']}
  | geo_components | sort pid"
```
```mdtest-output
{pid:"Lac Bonhomme",cluster:"Lac Bonhomme"}
{pid:"Lac Delage",cluster:"Lac Delage"}
{pid:"Lac Saint-Charles",cluster:"Lac Delage"}
{pid:"Lac-Beauport",cluster:"Lac Bonhomme"}
```

---

**Which wetlands form one complex?**  Four made-up wetlands near Lac Saint-Charles; the first three touch from one to the next:

```mdtest-command dir=lib
for t in "fid milieux"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use milieux ~/milieux.json
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "from milieux | values {layer:'mh', fid, geometry} | geo_prepare"
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "geo_contacts 'mh', 'mh' | load geo_contacts"
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-knn.spq -I geo-cluster.spq -s -c "geo_cluster_intersecting 'mh' | sort pid"
```
```mdtest-output
{pid:1,cluster:1}
{pid:2,cluster:1}
{pid:3,cluster:1}
{pid:4,cluster:4}
```

Wetlands 1, 2 and 3 are one complex (cluster 1); wetland 4 is alone.

---

**Three service areas for eight charging stations**, by k-means on their coordinates projected to Québec Lambert (metres):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values {pid:tid, p:st_transform(st_point(lon, lat), 4326, 32198)} | values {pid, x:p.coordinates[0], y:p.coordinates[1]}" ~/bornes.json > ~/bornes.sup
sh ../scripts/geo-kmeans.sh 3 ~/bornes.sup ~/zones.bsup
super -s -c "aggregate stations:=collect(pid) by c | sort c" ~/zones.bsup
```
```mdtest-output
{c:0,stations:[4,1]}
{c:1,stations:[7,6,8]}
{c:2,stations:[5,2,3]}
```

## See also

- [geo_dbscan, geo_cluster_within](geo_dbscan.md), clusters of density
- [geo_overlay](../multi-step/geo_overlay.md): `union` with one layer, the aggregate `ST_Union(geom)`
- PostGIS [ST_ClusterIntersectingWin](https://postgis.net/docs/ST_ClusterIntersectingWin.html),
  [ST_ClusterKMeans](https://postgis.net/docs/ST_ClusterKMeans.html)
