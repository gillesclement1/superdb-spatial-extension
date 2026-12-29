# Pavages {#tessellations}

Un pavage recouvre le plan de cellules, sans lacune ni chevauchement. Dénombrer des points ou mesurer des polygones
par cellule produit des cartes et des statistiques fondées sur des unités de forme et de taille identiques, ce que
les limites administratives ne permettent pas.

**Sous `super db` seulement.** [spatial.voronoi et spatial.delaunay](../operators/geo_voronoi.md) lisent des tables de la base
de données (geo_knn_points, geo_knn_counts). Ils s'exécutent donc sous `super db` ; sous `super -c`, la requête
s'interrompt sur une erreur (voir [Requêtes sur des fichiers, requêtes sur une base de
données](../queries.md#queries-on-files-queries-on-a-database)).

| Entrée | Genre | Cellules | Rôle |
|---|---|---|---|
| [spatial.hex_bin](../operators/geo_hex.md) | opérateur, fonctions | hexagones d'une grille fixe en conique conforme de Lambert du Québec | l'hexagone de chaque point, et les points de chaque hexagone |
| [spatial.scan](../operators/geo_scan.md) | opérateur | carrés ou hexagones de n'importe quelle grille planaire | les cellules dont le centre se trouve dans chaque polygone : la conversion en mode matriciel |
| [spatial.voronoi, spatial.delaunay](../operators/geo_voronoi.md) | opérateurs | la cellule de chaque point, c'est-à-dire la partie du plan plus proche de ce point que de tout autre ; triangles de Delaunay | la zone la plus proche de chaque point, en distance à vol d'oiseau (et non selon le réseau routier) |

Les hexagones sont habituellement retenus pour les cartes de densité : les centres de tous les voisins se trouvent à la
même distance du centre de la cellule, et le contour hexagonal épouse mieux les motifs courbes que le carré. Les grilles
carrées conviennent aux données matricielles et aux tuiles d'images.

Les hexagones et les carrés forment des grilles fixes. Les cellules de Voronoï, en revanche, se construisent à partir
des points eux-mêmes, une par point : elles sont petites là où les points sont denses et grandes là où ils sont épars.
Pour permettre la comparaison sur des données réelles, chaque page présente une carte : les commerces de Montréal
dénombrés par hexagone ([spatial.hex_bin](../operators/geo_hex.md#common-uses)), et l'hôpital le plus proche de chaque lieu
du Bas-Saint-Laurent sous forme de cellules de Voronoï ([spatial.voronoi](../operators/geo_voronoi.md#common-uses)).
