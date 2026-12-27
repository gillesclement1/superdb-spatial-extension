# Mesurer {#measuring}

De quelle taille, de quelle longueur et à quelle distance. Les mesures sont en mètres et en mètres carrés sur l'ellipsoïde WGS 84, sauf si une
page dit le contraire. Quelle fonction employer, dans quel système et quelle unité, et quand la réponse peut tromper : voir
[Comprendre les distances, les superficies et les unités](../../geospatial/units.md).

**Sous `super db` seulement.** [geo_intersection_area, geo_area_shares, geo_length_in](../operators/geo_intersection_area.md) (et geo_crossings) lisent des tables de la base de données (geo_acells, geo_aedges, geo_across, geo_bands, geo_boxes) : ils s'exécutent sous
`super db`, et sous `super -c` la requête s'arrête sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

En longitude et latitude, l'unité de chaque réponse (en coordonnées projetées, les unités de la projection, dans le
plan) :

| Entrée | Genre | Ce à quoi elle répond | Unité |
|---|---|---|---|
| [geo_area](../operators/geo_area.md) | opérateur | la superficie géodésique de chaque polygone | m², ellipsoïde |
| [geo_intersection_area](../operators/geo_intersection_area.md) | opérateur | la superficie partagée par des polygones de deux couches, la longueur de lignes à l'intérieur de polygones | m², m, ellipsoïde ; longitude et latitude seulement |
| [Distances geo_*](../operators/geo_measures.md) | opérateurs | la distance des points d'une couche aux polygones d'une autre | m, ellipsoïde |
| [Mesures](../functions/st_measures.md) | fonctions | superficies, longueurs et distances d'une géométrie ou d'une paire | m², m, ellipsoïde |
| [Comparer deux géométries](../functions/st_compare.md) | fonctions | l'écart entre deux géométries en tant que formes (Hausdorff, Fréchet), leurs points les plus éloignés | **degrés**, planaire : projetez d'abord pour obtenir des mètres |
| [Lignes](../functions/st_lines.md) | fonctions | où tombe un point le long d'une ligne, et des lignes coupées, nouées, fusionnées ou subdivisées | fractions ; m, ellipsoïde |
| [Géodésie](../functions/geo_geodesy.md) | fonctions | distance géodésique entre deux points, superficies d'arêtes | m, m², ellipsoïde |
| [Distance sur la sphère et point le plus proche](../functions/st_closest.md) | fonctions | distances sur la sphère, points les plus proches | m, sphère |
| [Azimut et projection](../functions/st_azimuth.md) | fonctions | directions et destinations | radians dans le sens horaire à partir du nord ; m |
| [Référencement linéaire](../functions/st_linear_referencing.md) | fonctions | points et parties d'une ligne selon une fraction de sa longueur | fractions de la longueur géodésique |
