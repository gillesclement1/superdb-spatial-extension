# Voisins et grappes {#neighbours-and-clusters}

Ces entrées déterminent les points les plus proches de chaque point, ainsi que les groupes de points qui forment des
grappes.

**Sous `super db` seulement.** [geo_knn, geo_knn_others](../operators/geo_knn.md), [geo_dbscan, geo_cluster_within](../operators/geo_dbscan.md) et [geo_cluster_intersecting](../operators/geo_cluster.md) lisent des tables de la base de données (geo_knn_points, geo_knn_counts, et celles de geo_prepare). Ils s'exécutent
donc sous `super db` ; sous `super -c`, la requête s'interrompt sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

| Entrée | Genre | Questions traitées |
|---|---|---|
| [geo_knn](../operators/geo_knn.md) | opérateur | les N points d'une couche les plus proches de chaque point, avec leur distance géodésique |
| [geo_knn_others](../operators/geo_knn.md) | opérateur | la même recherche, parmi les points de la couche elle-même |
| [geo_dbscan](../operators/geo_dbscan.md) | opérateur | les grappes de densité des points (DBSCAN), et les points de bruit |
| [geo_cluster_within](../operators/geo_dbscan.md) | opérateur | les groupes de points reliés de proche en proche par des voisins situés à moins d'une distance donnée |
| [geo_components, geo_cluster_intersecting, geo-kmeans.sh](../operators/geo_cluster.md) | opérateurs, plusieurs étapes | les composantes connexes d'un graphe quelconque, les groupes de polygones qui s'intersectent, les k-moyennes |

La couche se prépare une seule fois avec [geo_prepare_knn](../operators/geo_knn.md) (voir
[Préparer les couches](../preparer/index-spatial.md)). La recherche des plus proches voisins constitue également la
première étape du regroupement en grappes et du [pavage de Voronoï](../operators/geo_voronoi.md).
