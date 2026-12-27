# Interroger {#query}

La seconde moitié de l'extension répond à des questions sur des données déjà en place :
où est chaque point, quelles formes se rencontrent, à quelle distance, de quelle taille. Les fonctions
répondent pour une valeur à la fois ; les opérateurs qui mettent des couches entières en relation lisent
les jeux de données préparés de [Préparer les couches](../preparer/index-spatial.md) :
on prépare une fois, on interroge maintes fois.

Chaque entrée est marquée **opérateur** (un opérateur de flux, une étape du pipeline, pour des couches
entières) ou **fonction** (une fonction scalaire, pour une valeur à la fois).

| Section | Ce à quoi elle répond | PostGIS |
|---|---|---|
| [Situer et mettre en relation](relations.md) | quel polygone contient un point ; quels polygones se rencontrent, et comment | `ST_Contains`, `ST_Intersects`, `ST_Relate` |
| [Mesurer](mesurer.md) | superficies, longueurs, distances, directions | `ST_Area`, `ST_Distance`, `ST_Azimuth` |
| [Voisins et grappes](voisins.md) | les N points les plus proches de chaque point ; les grappes de densité | `ORDER BY geom <-> point LIMIT N`, `ST_ClusterDBSCAN` |
| [Lire les géométries](lire.md) | les parties, les limites et le texte d'une géométrie | accesseurs, `Box2D`, `ST_AsText` |

Ces entrées ne modifient pas les couches, à une exception près : les contacts que
[geo_de9im_staged](../operators/geo_de9im.md) lit sont d'abord chargés dans la
table de travail `geo9_contacts`.
