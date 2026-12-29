# Neighbours and Clusters

Which points are nearest to each point, and which points group together.

**Under `super db` only.**  [spatial.knn, spatial.knn_others](../operators/geo_knn.md), [spatial.dbscan, spatial.cluster_within](../operators/geo_dbscan.md) and [spatial.cluster_intersecting](../operators/geo_cluster.md) read tables of the database (geo_knn_points, geo_knn_counts, and those of spatial.prepare): they run under
`super db`, and under `super -c` the query stops with an error (see
[Queries on Files, Queries on a Database](../queries.md#queries-on-files-queries-on-a-database)).

| Entry | Kind | What it answers |
|---|---|---|
| [spatial.knn](../operators/geo_knn.md) | operator | the N points of a layer nearest to each point, with their geodesic distance |
| [spatial.knn_others](../operators/geo_knn.md) | operator | the same among the points of the layer itself |
| [spatial.dbscan](../operators/geo_dbscan.md) | operator | the clusters of density of the points (DBSCAN), and the noise |
| [spatial.cluster_within](../operators/geo_dbscan.md) | operator | the groups of points linked by neighbours within a distance |
| [spatial.components, spatial.cluster_intersecting, geo-kmeans.sh](../operators/geo_cluster.md) | operators, multi-step | the connected components of any graph, the groups of intersecting polygons, k-means |

The layer is prepared once by [spatial.prepare_knn](../operators/geo_knn.md) (see [Preparing Layers](../preparer/index-spatial.md)).
Nearest neighbours are also the first step of the clusters and of the [Voronoi tessellation](../operators/geo_voronoi.md).
