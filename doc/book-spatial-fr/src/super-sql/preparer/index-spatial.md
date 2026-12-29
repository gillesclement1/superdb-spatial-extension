# Préparer les couches {#preparing-layers}

Certains opérateurs de la partie [Interroger](../interroger/intro.md) mettent des couches en relation : ils déterminent
quel polygone contient chaque point, ou quels polygones s'intersectent. Ils lisent des tables préparées une seule fois
par couche. Ces tables constituent l'index spatial de l'extension ; elles sont conservées dans une base de données
SuperDB et remplissent le rôle d'un index GiST.

| Entrée | Genre | Rôle |
|---|---|---|
| [spatial.prepare](../operators/geo_prepare.md) | opérateur | convertit une couche de polygones en jeux de données préparés, destinés à chaque opérateur de requête |
| [spatial.prepare_knn](../operators/geo_knn.md) | opérateur | répartit les points d'une couche dans les tables de cellules qu'utilisent `spatial.knn` et `spatial.voronoi` |
| [Utilitaires geo_*](../operators/geo_utilities.md) | opérateurs | normalisent des fichiers de polygones, calculent des rectangles englobants, joignent points et rectangles sur une grille |
