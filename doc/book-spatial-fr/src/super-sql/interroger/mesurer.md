# Mesurer {#measuring}

Ces entrées calculent des superficies, des longueurs et des distances. Sauf indication contraire sur la page, les
mesures s'expriment en mètres et en mètres carrés, sur l'ellipsoïde WGS 84. Pour choisir la fonction, le système de
référence et l'unité appropriés, et pour connaître les cas où le résultat peut induire en erreur, voir
[Comprendre les distances, les superficies et les unités](../../geospatial/units.md).

**Sous `super db` seulement.** [spatial.intersection_area, spatial.area_shares, spatial.length_in](../operators/geo_intersection_area.md) (et spatial.crossings) lisent des tables de la base de données (geo_acells, geo_aedges, geo_across, geo_bands, geo_boxes). Ils s'exécutent
donc sous `super db` ; sous `super -c`, la requête s'interrompt sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

Le tableau indique l'unité de chaque résultat pour des données en longitude et latitude ; en coordonnées projetées, le
calcul s'effectue dans le plan, dans les unités de la projection :

| Entrée | Genre | Questions traitées | Unité |
|---|---|---|---|
| [spatial.areas](../operators/geo_area.md) | opérateur | la superficie géodésique de chaque polygone | m², ellipsoïde |
| [spatial.intersection_area](../operators/geo_intersection_area.md) | opérateur | la superficie commune à des polygones de deux couches, la longueur des lignes situées à l'intérieur de polygones | m², m, ellipsoïde ; longitude et latitude seulement |
| [Distances geo_*](../operators/geo_measures.md) | opérateurs | la distance entre les points d'une couche et les polygones d'une autre | m, ellipsoïde |
| [Mesures](../functions/st_measures.md) | fonctions | superficies, longueurs et distances d'une géométrie ou d'une paire de géométries | m², m, ellipsoïde |
| [Comparer deux géométries](../functions/st_compare.md) | fonctions | l'écart de forme entre deux géométries (Hausdorff, Fréchet), leurs points les plus éloignés | **degrés**, planaire : projetez d'abord pour obtenir des mètres |
| [Lignes](../functions/st_lines.md) | fonctions | la position d'un point le long d'une ligne ; le découpage, le nœudage, la fusion ou la subdivision de lignes | fractions ; m, ellipsoïde |
| [Géodésie](../functions/geo_geodesy.md) | fonctions | la distance géodésique entre deux points, les superficies sous les arêtes | m, m², ellipsoïde |
| [Distance sur la sphère et point le plus proche](../functions/st_closest.md) | fonctions | distances sur la sphère, points les plus proches | m, sphère |
| [Azimut et projection](../functions/st_azimuth.md) | fonctions | les directions et les points de destination | radians, dans le sens horaire à partir du nord ; m |
| [Référencement linéaire](../functions/st_linear_referencing.md) | fonctions | les points et les portions d'une ligne, désignés par une fraction de sa longueur | fractions de la longueur géodésique |
