# Neighbours and Clusters

| Entry | Kind | What it answers |
|---|---|---|
| [geo_knn](../operators/geo_knn.md) | operator | the N points of a layer nearest to each point, with their geodesic distance |
| [geo_knn_others](../operators/geo_knn.md) | operator | the same among the points of the layer itself |
| [geo_dbscan](../operators/geo_dbscan.md) | operator | the clusters of density of the points (DBSCAN), and the noise |
| [geo_cluster_within](../operators/geo_dbscan.md) | operator | the groups of points linked by neighbours within a distance |

The layer is prepared once by [geo_prepare_knn](../operators/geo_knn.md) (see [Preparing Layers](../preparer/index-spatial.md)).
Nearest neighbours are also the first step of the clusters and of the [Voronoi tessellation](../operators/geo_voronoi.md).
