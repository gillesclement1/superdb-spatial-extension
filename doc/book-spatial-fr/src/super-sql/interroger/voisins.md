# Voisins et grappes {#neighbours-and-clusters}

Quels points sont les plus proches de chaque point, et quels points se regroupent.

**Sous `super db` seulement.** [geo_knn, geo_knn_others](../operators/geo_knn.md), [geo_dbscan, geo_cluster_within](../operators/geo_dbscan.md) et [geo_cluster_intersecting](../operators/geo_cluster.md) lisent des tables de la base de données (geo_knn_points, geo_knn_counts, et celles de geo_prepare) : ils s'exécutent sous
`super db`, et sous `super -c` la requête s'arrête sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

| Entrée | Genre | Ce à quoi elle répond |
|---|---|---|
| [geo_knn](../operators/geo_knn.md) | opérateur | les N points d'une couche les plus proches de chaque point, avec leur distance géodésique |
| [geo_knn_others](../operators/geo_knn.md) | opérateur | la même chose parmi les points de la couche elle-même |
| [geo_dbscan](../operators/geo_dbscan.md) | opérateur | les grappes de densité des points (DBSCAN), et le bruit |
| [geo_cluster_within](../operators/geo_dbscan.md) | opérateur | les groupes de points reliés par des voisins à moins d'une distance donnée |
| [geo_components, geo_cluster_intersecting, geo-kmeans.sh](../operators/geo_cluster.md) | opérateurs, plusieurs étapes | les composantes connexes de n'importe quel graphe, les groupes de polygones qui s'intersectent, les k-moyennes |

La couche est préparée une fois par [geo_prepare_knn](../operators/geo_knn.md) (voir [Préparer les couches](../preparer/index-spatial.md)).
Les plus proches voisins sont aussi la première étape des grappes et du [pavage de Voronoï](../operators/geo_voronoi.md).
