# Voisins et grappes {#neighbours-and-clusters}

Ces entrées déterminent les points les plus proches de chaque point, ainsi que les groupes de points qui forment des
grappes.

**Sous `super db` seulement.** [spatial.knn, spatial.knn_others](../operators/geo_knn.md), [spatial.dbscan, spatial.cluster_within](../operators/geo_dbscan.md) et [spatial.cluster_intersecting](../operators/geo_cluster.md) lisent des tables de la base de données (geo_knn_points, geo_knn_counts, et celles de spatial.prepare). Ils s'exécutent
donc sous `super db` ; sous `super -c`, la requête s'interrompt sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

| Entrée | Genre | Questions traitées |
|---|---|---|
| [spatial.knn](../operators/geo_knn.md) | opérateur | les N points d'une couche les plus proches de chaque point, avec leur distance géodésique |
| [spatial.knn_others](../operators/geo_knn.md) | opérateur | la même recherche, parmi les points de la couche elle-même |
| [spatial.dbscan](../operators/geo_dbscan.md) | opérateur | les grappes de densité des points (DBSCAN), et les points de bruit |
| [spatial.cluster_within](../operators/geo_dbscan.md) | opérateur | les groupes de points reliés de proche en proche par des voisins situés à moins d'une distance donnée |
| [spatial.components, spatial.cluster_intersecting, geo-kmeans.sh](../operators/geo_cluster.md) | opérateurs, plusieurs étapes | les composantes connexes d'un graphe quelconque, les groupes de polygones qui s'intersectent, les k-moyennes |

La couche se prépare une seule fois avec [spatial.prepare_knn](../operators/geo_knn.md) (voir
[Préparer les couches](../preparer/index-spatial.md)). La recherche des plus proches voisins constitue également la
première étape du regroupement en grappes et du [pavage de Voronoï](../operators/geo_voronoi.md).
