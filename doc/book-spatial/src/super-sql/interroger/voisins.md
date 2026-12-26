# Neighbours and Clusters

Which points are nearest to each point, and which points group together.

**Under `super db` only.**  [geo_knn, geo_knn_others](../operators/geo_knn.md), [geo_dbscan, geo_cluster_within](../operators/geo_dbscan.md) and [geo_cluster_intersecting](../operators/geo_cluster.md) read tables of the database (geo_knn_points, geo_knn_counts, and those of geo_prepare): they run under
`super db`, and under `super -c` the query stops with an error (see
[Queries on Files, Queries on a Database](../queries.md#queries-on-files-queries-on-a-database)).

| Entry | Kind | What it answers |
|---|---|---|
| [geo_knn](../operators/geo_knn.md) | operator | the N points of a layer nearest to each point, with their geodesic distance |
| [geo_knn_others](../operators/geo_knn.md) | operator | the same among the points of the layer itself |
| [geo_dbscan](../operators/geo_dbscan.md) | operator | the clusters of density of the points (DBSCAN), and the noise |
| [geo_cluster_within](../operators/geo_dbscan.md) | operator | the groups of points linked by neighbours within a distance |
| [geo_components, geo_cluster_intersecting, geo-kmeans.sh](../operators/geo_cluster.md) | operators, multi-step | the connected components of any graph, the groups of intersecting polygons, k-means |

The layer is prepared once by [geo_prepare_knn](../operators/geo_knn.md) (see [Preparing Layers](../preparer/index-spatial.md)).
Nearest neighbours are also the first step of the clusters and of the [Voronoi tessellation](../operators/geo_voronoi.md).
