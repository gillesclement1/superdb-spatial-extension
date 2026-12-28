# Préparer les couches {#preparing-layers}

Certains opérateurs de la partie [Interroger](../interroger/intro.md) mettent des couches en relation : quel polygone
contient chaque point, quels polygones se rencontrent. Ils lisent des tables qu'on prépare une fois par couche. Ces
tables forment l'index spatial de l'extension ; elles sont conservées dans une base de données SuperDB et tiennent
lieu d'index GiST.

| Entrée | Genre | Ce qu'elle fait |
|---|---|---|
| [geo_prepare](../operators/geo_prepare.md) | opérateur | convertit une couche de polygones en jeux de données préparés pour chaque opérateur de requête |
| [geo_prepare_knn](../operators/geo_knn.md) | opérateur | range les points d'une couche dans les tables de cellules de `geo_knn` et de `geo_voronoi` |
| [Utilitaires geo_*](../operators/geo_utilities.md) | opérateurs | normalisent des fichiers de polygones, calculent des boîtes, joignent points et boîtes sur une grille |
