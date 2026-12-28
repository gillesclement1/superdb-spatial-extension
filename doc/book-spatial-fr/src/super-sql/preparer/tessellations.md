# Pavages {#tessellations}

Un pavage recouvre le plan de cellules, sans vide ni chevauchement. Compter des points ou mesurer des polygones par
cellule produit des cartes et des statistiques fondées sur des unités toutes semblables, ce que les limites
administratives ne permettent pas.

**Sous `super db` seulement.** [geo_voronoi et geo_delaunay](../operators/geo_voronoi.md) lisent des tables de la base de données (geo_knn_points, geo_knn_counts). Ils s'exécutent
donc sous `super db` ; sous `super -c`, la requête s'arrête sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

| Entrée | Genre | Cellules | Ce qu'elle fait |
|---|---|---|---|
| [geo_hex_bin](../operators/geo_hex.md) | opérateur, fonctions | hexagones d'une grille fixe en conique conforme de Lambert du Québec | l'hexagone de chaque point, et les points de chaque hexagone |
| [geo_scan](../operators/geo_scan.md) | opérateur | carrés ou hexagones de n'importe quelle grille planaire | les cellules dont le centre tombe dans chaque polygone : la conversion en mode matriciel |
| [geo_voronoi, geo_delaunay](../operators/geo_voronoi.md) | opérateurs | la cellule de chaque point, la partie du plan la plus proche de lui ; triangles de Delaunay | la zone la plus proche de chaque point, à vol d'oiseau (et non par la route) |

On choisit d'habitude les hexagones pour les cartes de densité : tous les voisins se trouvent à la même distance du
centre, et le contour hexagonal épouse mieux les motifs courbes que le carré. Les grilles carrées conviennent aux
données matricielles et aux tuiles d'images.

Les hexagones et les carrés forment des grilles fixes. Les cellules de Voronoï, elles, se construisent à partir des
points eux-mêmes, une par point : petites là où les points sont denses, grandes là où ils sont épars. Pour les
comparer sur des données réelles, chaque page en montre une carte : les commerces de Montréal comptés par hexagone
([geo_hex_bin](../operators/geo_hex.md#common-uses)), et l'hôpital le plus proche de chaque lieu du Bas-Saint-Laurent
sous forme de cellules de Voronoï ([geo_voronoi](../operators/geo_voronoi.md#common-uses)).
