# Mesurer {#measuring}

Ces entrées répondent aux questions de taille, de longueur et de distance. Sauf mention contraire sur la page, les
mesures s'expriment en mètres et en mètres carrés, sur l'ellipsoïde WGS 84. Pour savoir quelle fonction employer,
dans quel système et dans quelle unité, et dans quels cas la réponse peut tromper, voir
[Comprendre les distances, les superficies et les unités](../../geospatial/units.md).

**Sous `super db` seulement.** [geo_intersection_area, geo_area_shares, geo_length_in](../operators/geo_intersection_area.md) (et geo_crossings) lisent des tables de la base de données (geo_acells, geo_aedges, geo_across, geo_bands, geo_boxes). Ils s'exécutent
donc sous `super db` ; sous `super -c`, la requête s'arrête sur une erreur (voir
[Requêtes sur des fichiers, requêtes sur une base de données](../queries.md#queries-on-files-queries-on-a-database)).

Le tableau donne l'unité de chaque réponse pour des données en longitude et en latitude ; en coordonnées projetées,
le calcul se fait dans le plan, dans les unités de la projection :

| Entrée | Genre | Ce à quoi elle répond | Unité |
|---|---|---|---|
| [geo_area](../operators/geo_area.md) | opérateur | la superficie géodésique de chaque polygone | m², ellipsoïde |
| [geo_intersection_area](../operators/geo_intersection_area.md) | opérateur | la superficie commune à des polygones de deux couches, la longueur des lignes situées à l'intérieur de polygones | m², m, ellipsoïde ; longitude et latitude seulement |
| [Distances geo_*](../operators/geo_measures.md) | opérateurs | la distance entre les points d'une couche et les polygones d'une autre | m, ellipsoïde |
| [Mesures](../functions/st_measures.md) | fonctions | superficies, longueurs et distances d'une géométrie ou d'une paire | m², m, ellipsoïde |
| [Comparer deux géométries](../functions/st_compare.md) | fonctions | l'écart de forme entre deux géométries (Hausdorff, Fréchet), leurs points les plus éloignés | **degrés**, planaire : projetez d'abord pour obtenir des mètres |
| [Lignes](../functions/st_lines.md) | fonctions | la position d'un point le long d'une ligne ; des lignes coupées, nouées, fusionnées ou subdivisées | fractions ; m, ellipsoïde |
| [Géodésie](../functions/geo_geodesy.md) | fonctions | la distance géodésique entre deux points, les superficies sous les arêtes | m, m², ellipsoïde |
| [Distance sur la sphère et point le plus proche](../functions/st_closest.md) | fonctions | distances sur la sphère, points les plus proches | m, sphère |
| [Azimut et projection](../functions/st_azimuth.md) | fonctions | les directions et les destinations | radians dans le sens horaire à partir du nord ; m |
| [Référencement linéaire](../functions/st_linear_referencing.md) | fonctions | les points et les parties d'une ligne, désignés par une fraction de sa longueur | fractions de la longueur géodésique |
