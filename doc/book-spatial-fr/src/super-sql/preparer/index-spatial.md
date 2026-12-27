# Préparer les couches {#preparing-layers}

Les opérateurs d'[Interroger](../interroger/intro.md) qui mettent des couches en relation (quel
polygone contient chaque point, quels polygones se rencontrent) lisent des tables préparées une fois par
couche : l'index spatial de l'extension, gardé dans une base de données SuperDB, à la place
d'un index GiST.

| Entrée | Genre | Ce qu'elle fait |
|---|---|---|
| [geo_prepare](../operators/geo_prepare.md) | opérateur | une couche de polygones vers les jeux de données préparés de chaque opérateur de requête |
| [geo_prepare_knn](../operators/geo_knn.md) | opérateur | les points d'une couche vers les tables de cellules de `geo_knn` et de `geo_voronoi` |
| [Utilitaires geo_*](../operators/geo_utilities.md) | opérateurs | fichiers de polygones normalisés, boîtes, et jointure sur une grille de points et de boîtes |
