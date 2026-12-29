# Interroger {#query}

La seconde moitié de l'extension interroge des données déjà chargées : quel polygone contient chaque point, quelles
géométries se rencontrent, à quelle distance elles se trouvent, quelle est leur taille. Les fonctions traitent une
valeur à la fois. Les opérateurs qui mettent des couches entières en relation lisent les jeux de données préparés
décrits dans [Préparer les couches](../preparer/index-spatial.md) : une couche se prépare une seule fois, puis
s'interroge autant de fois que nécessaire.

Chaque entrée porte la mention **opérateur** (un opérateur de flux, qui constitue une étape du pipeline de traitement
et traite des couches entières) ou **fonction** (une fonction scalaire, qui traite une valeur à la fois).

| Section | Questions traitées | PostGIS |
|---|---|---|
| [Situer et mettre en relation](relations.md) | quel polygone contient un point ; quels polygones se rencontrent, et de quelle façon | `ST_Contains`, `ST_Intersects`, `ST_Relate` |
| [Mesurer](mesurer.md) | superficies, longueurs, distances, directions | `ST_Area`, `ST_Distance`, `ST_Azimuth` |
| [Voisins et grappes](voisins.md) | les N points les plus proches de chaque point ; les grappes de densité | `ORDER BY geom <-> point LIMIT N`, `ST_ClusterDBSCAN` |
| [Lire les géométries](lire.md) | les parties, les bornes et la représentation textuelle d'une géométrie | accesseurs, `Box2D`, `ST_AsText` |

Ces entrées ne modifient pas les couches, à une exception près : [spatial.de9im_staged](../operators/geo_de9im.md)
commence par charger dans la table de travail `de9im_contacts` les contacts qu'il lit ensuite.
