# Interroger {#query}

La seconde moitié de l'extension interroge des données déjà en place : où se trouve chaque point, quelles formes se
rencontrent, à quelle distance, de quelle taille. Les fonctions répondent pour une valeur à la fois. Les opérateurs qui
mettent des couches entières en relation lisent les jeux de données préparés décrits dans
[Préparer les couches](../preparer/index-spatial.md) : on prépare une fois, puis on interroge autant de fois qu'on
veut.

Chaque entrée porte la mention **opérateur** (un opérateur de flux, qui forme une étape du pipeline et traite des
couches entières) ou **fonction** (une fonction scalaire, qui traite une valeur à la fois).

| Section | Ce à quoi elle répond | PostGIS |
|---|---|---|
| [Situer et mettre en relation](relations.md) | quel polygone contient un point ; quels polygones se rencontrent, et comment | `ST_Contains`, `ST_Intersects`, `ST_Relate` |
| [Mesurer](mesurer.md) | superficies, longueurs, distances, directions | `ST_Area`, `ST_Distance`, `ST_Azimuth` |
| [Voisins et grappes](voisins.md) | les N points les plus proches de chaque point ; les grappes de densité | `ORDER BY geom <-> point LIMIT N`, `ST_ClusterDBSCAN` |
| [Lire les géométries](lire.md) | les parties, les bornes et le texte d'une géométrie | accesseurs, `Box2D`, `ST_AsText` |

Ces entrées ne modifient pas les couches, à une exception près : [geo_de9im_staged](../operators/geo_de9im.md)
charge d'abord les contacts qu'il lit dans la table de travail `geo9_contacts`.
