# Pavages {#tessellations}

Un pavage couvre le plan de cellules, sans vides ni chevauchements. Compter des points ou mesurer des polygones par
cellule donne des cartes et des statistiques dont les unités sont toutes semblables, contrairement aux limites administratives.

**Sous `super db` seulement.** [geo_voronoi et geo_delaunay](../operators/geo_voronoi.md) lisent des tables de la base de données (geo_knn_points, geo_knn_counts) : ils s'exécutent sous
`super db`, et sous `super -c` la requête s'arrête sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

| Entrée | Genre | Cellules | Ce qu'elle fait |
|---|---|---|---|
| [geo_hex_bin](../operators/geo_hex.md) | opérateur, fonctions | hexagones d'une grille fixe en conique conforme de Lambert du Québec | l'hexagone de chaque point, et les points de chaque hexagone |
| [geo_scan](../operators/geo_scan.md) | opérateur | carrés ou hexagones de n'importe quelle grille planaire | les cellules dont le centre est dans chaque polygone : la conversion en mode matriciel |
| [geo_voronoi, geo_delaunay](../operators/geo_voronoi.md) | opérateurs | la cellule de chaque point, la partie du plan la plus proche de lui ; triangles de Delaunay | la zone la plus proche de chaque point, à vol d'oiseau (pas par la route) |

Les hexagones sont le choix habituel pour les cartes de densité : chaque voisin est à la même distance du centre, et leur
contour suit mieux les motifs courbes que celui des carrés. Les grilles carrées correspondent aux données matricielles et aux tuiles d'images.

Les hexagones et les carrés sont des grilles fixes ; les cellules de Voronoï sont construites à partir des points eux-mêmes, une par point, petites là où
les points sont denses et grandes là où ils sont épars. Pour les comparer sur des données réelles, les pages montrent chacune sur une carte : les commerces de Montréal
comptés par hexagone ([geo_hex_bin](../operators/geo_hex.md#common-uses)) et l'hôpital le plus proche de chaque lieu du
Bas-Saint-Laurent sous forme de cellules de Voronoï ([geo_voronoi](../operators/geo_voronoi.md#common-uses)).
