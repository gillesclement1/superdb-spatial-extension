# Trouver par tâche {#find-by-task}

Cette page part de la question posée. Chaque ligne indique l'entrée à employer et, pour le lecteur qui aborde les
données spatiales, la page du parcours qui en explique le principe.

## Charger, vérifier et convertir {#load-check-and-convert}

| Je veux… | J'emploie | Pour comprendre |
|---|---|---|
| lire ligne par ligne un fichier GeoJSON provenant d'un portail de données ouvertes | `unnest features \| values {...properties, geometry}` | [Du GeoJSON à une couche](geospatial/geojson.md) |
| lire du GeoParquet, du Shapefile, du GeoPackage, du WKT, du WKB | [Lire les données](super-sql/preparer/lire.md), [Formats de fichiers](super-sql/preparer/formats.md) | [Du GeoJSON à une couche](geospatial/geojson.md) |
| convertir une adresse civique du Québec en position | [geo_geocode](super-sql/operators/geo_geocode.md) | [Coordonnées et systèmes de référence](geospatial/coordinates.md) |
| passer de la longitude et de la latitude à une projection, ou l'inverse, par exemple pour ramener en degrés une couche projetée avant `geo_prepare` ou `geo_knn`, qui n'acceptent que des degrés | [st_transform](super-sql/functions/st_transform.md) | [Coordonnées et systèmes de référence](geospatial/coordinates.md) |
| trouver les polygones non valides d'une couche, et la raison de chaque défaut | [geo_validate](super-sql/operators/geo_validate.md) | [Qualité des données](geospatial/quality.md) |
| les réparer | [geo_makevalid](super-sql/multi-step/geo_makevalid.md) | [Qualité des données](geospatial/quality.md) |
| simplifier une couche sans ouvrir d'interstices entre voisins | [geo_simplify](super-sql/operators/geo_simplify.md) | [Qualité des données](geospatial/quality.md#fidelity-and-level-of-detail) |
| enregistrer une couche sous forme typée, ou la réécrire en GeoJSON | [Requêtes sur les géométries typées](super-sql/typed-geometries.md) | [Les géométries comme valeurs de l'ADM](geospatial/adm-values.md) |
| lire les coordonnées d'une géométrie, son nombre de points, ses parties ou ses anneaux | [Accesseurs](super-sql/functions/st_accessors.md) | [Les géométries comme valeurs de l'ADM](geospatial/adm-values.md) |

## Situer et mettre en relation {#locate-and-relate}

| Je veux… | J'emploie | Pour comprendre |
|---|---|---|
| savoir quel polygone contient un point | [st_contains, st_covers, st_intersects](super-sql/functions/st_predicates.md) | [Relations](geospatial/relations.md) |
| savoir quel polygone contient chaque point d'une couche | [geo_locate](super-sql/operators/geo_locate.md) | [Rectangles englobants, index et jointures spatiales](geospatial/boxes.md) |
| sélectionner rapidement les lignes proches d'un lieu | [Filtrer par rectangle englobant, puis affiner](super-sql/functions/st_bbox.md#filter-by-box-then-refine), [L'indexation spatiale à la manière de l'ADM](spatial-indexing.md) | [Rectangles englobants, index et jointures spatiales](geospatial/boxes.md) |
| savoir quels polygones de deux couches s'intersectent, ou lesquels sont situés dans d'autres | [geo_relate](super-sql/operators/geo_relate.md) | [Relations](geospatial/relations.md) |
| savoir si deux polygones se touchent, se chevauchent ou se croisent | [geo_de9im_staged](super-sql/operators/geo_de9im.md) | [La matrice DE-9IM, pas à pas](geospatial/relations.md#the-de-9im-matrix-step-by-step) |
| trouver les points situés à une distance donnée d'un lieu | [st_dwithin](super-sql/functions/st_measures.md#st_dwithin) | [Comprendre les distances, les superficies et les unités](geospatial/units.md) |
| trouver les N plus proches voisins de chaque point | [geo_knn](super-sql/operators/geo_knn.md) | [Comprendre les distances, les superficies et les unités](geospatial/units.md) |
| préparer une couche une seule fois, pour y mettre en relation des couches entières | [geo_prepare](super-sql/operators/geo_prepare.md) | [Rectangles englobants, index et jointures spatiales](geospatial/boxes.md) |
| écrire une jointure de deux couches sur une condition spatiale, en SQL ou en pipeline | [Joindre sur un prédicat spatial](joins.md) | [Rectangles englobants, index et jointures spatiales](geospatial/boxes.md) |
| regrouper les polygones qui se touchent, ou les points situés à une distance donnée les uns des autres | [geo_components, geo_cluster_intersecting](super-sql/operators/geo_cluster.md), [geo_cluster_within](super-sql/operators/geo_dbscan.md) | [Relations](geospatial/relations.md) |
| répartir des points en k groupes (k-moyennes) | [geo-kmeans.sh](super-sql/operators/geo_cluster.md#geo-kmeanssh) | [Semis de points](super-sql/statistiques/points.md) |

## Mesurer {#measure}

| Je veux… | J'emploie | Pour comprendre |
|---|---|---|
| la superficie d'un polygone, ou de chaque polygone d'une couche | [st_area](super-sql/functions/st_measures.md#st_area), [geo_area](super-sql/operators/geo_area.md) | [Mesurer sur une Terre courbe](geospatial/measuring.md) |
| la longueur d'une ligne, le périmètre d'un polygone | [st_length, st_perimeter](super-sql/functions/st_measures.md) | [Mesurer sur une Terre courbe](geospatial/measuring.md) |
| la distance entre deux lieux | [st_distance](super-sql/functions/st_measures.md#st_distance) | [Comprendre les distances, les superficies et les unités](geospatial/units.md) |
| la distance de chaque point d'une couche aux polygones d'une autre | [geo_point_distance](super-sql/operators/geo_measures.md#geo_point_distance) | [Comprendre les distances, les superficies et les unités](geospatial/units.md) |
| la part de chaque polygone comprise dans un autre | [geo_intersection_area](super-sql/operators/geo_intersection_area.md) | [Construire des géométries](geospatial/building.md#cutting-and-combining-areas) |
| la longueur d'une route ou d'une rivière à l'intérieur de chaque polygone | [geo_length_in](super-sql/operators/geo_intersection_area.md) | [Mesurer sur une Terre courbe](geospatial/measuring.md) |
| l'écart entre deux contours, pour comparer deux versions d'une même limite | [st_hausdorffdistance, geo-frechet.sh](super-sql/functions/st_compare.md) | [Qualité des données](geospatial/quality.md#fidelity-and-level-of-detail) |
| un point à une distance donnée le long d'une ligne, ou la partie d'une ligne entre deux distances | [Référencement linéaire](super-sql/functions/st_linear_referencing.md) | [Mesurer sur une Terre courbe](geospatial/measuring.md) |
| la direction d'un point vers un autre (azimut) | [st_azimuth](super-sql/functions/st_azimuth.md) | [Comprendre les distances, les superficies et les unités](geospatial/units.md) |
| le point situé à une distance et dans une direction données à partir d'un point de départ | [st_project](super-sql/functions/st_azimuth.md#st_project) | [Mesurer sur une Terre courbe](geospatial/measuring.md) |

## Construire {#build}

| Je veux… | J'emploie | Pour comprendre |
|---|---|---|
| un point à partir de colonnes de longitude et de latitude, un rectangle ou une ligne à partir de nombres | [Constructeurs](super-sql/functions/st_constructors.md) | [Les géométries comme valeurs de l'ADM](geospatial/adm-values.md) |
| un point à l'intérieur de chaque polygone, pour y placer une étiquette ; le centre d'une forme | [geo_point_on_surface](super-sql/operators/geo_point_on_surface.md), [st_centroid](super-sql/functions/st_centroid.md) | [Construire des géométries](geospatial/building.md) |
| la zone tampon d'une largeur donnée autour d'une rivière ou d'une route | [geo_buffer](super-sql/multi-step/geo_buffer.md) | [Construire des géométries](geospatial/building.md#the-places-within-a-distance) |
| des polygones à partir de segments de frontière | [geo_build](super-sql/multi-step/geo_build.md) | [Construire des géométries](geospatial/building.md) |
| couper, fusionner ou diviser des lignes | [Lignes](super-sql/functions/st_lines.md) | [Construire des géométries](geospatial/building.md) |
| l'intersection, la différence ou l'union de deux couches | [geo_overlay](super-sql/multi-step/geo_overlay.md) | [Construire des géométries](geospatial/building.md#cutting-and-combining-areas) |
| la forme qui enveloppe un ensemble de points | [st_convexhull](super-sql/functions/st_hulls.md#st_convexhull), [geo_concavehull](super-sql/multi-step/geo_concavehull.md) | [Construire des géométries](geospatial/building.md#shapes-that-enclose) |
| compter des points dans des hexagones, ou découper l'espace en cellules | [geo_hex_bin](super-sql/operators/geo_hex.md), [geo_voronoi](super-sql/operators/geo_voronoi.md) | [Des comptes en hexagones ou une densité par noyau ?](super-sql/operators/geo_kde.md#counts-in-hexagons-or-a-kernel-density) |
| les cellules d'une grille dont le centre se trouve dans chaque polygone, à la manière d'une image matricielle | [geo_scan](super-sql/operators/geo_scan.md) | [Pavages](super-sql/preparer/tessellations.md) |
| une grille carrée sur une zone, ou des points aléatoires à l'intérieur | [geo_square_grid, st_generatepoints](super-sql/functions/st_points.md) | [Pavages](super-sql/preparer/tessellations.md) |
| déplacer une géométrie, la faire pivoter, la mettre à l'échelle ou l'aligner sur la grille | [Affinités, grille et découpage](super-sql/functions/st_affine.md) | [Construire des géométries](geospatial/building.md) |

## Analyser {#analyse}

| Je veux… | J'emploie | Pour comprendre |
|---|---|---|
| savoir si des valeurs semblables se regroupent dans l'espace | [geo_moran, geo_lisa](super-sql/operators/geo_moran.md), par permutation [geo_moran_mc](super-sql/operators/geo_moran_mc.md), [geo_geary](super-sql/operators/geo_geary.md) | [Autocorrélation spatiale](super-sql/statistiques/autocorrelation.md) |
| choisir quelles zones sont voisines, et avec quel poids | [geo_weights_*](super-sql/operators/geo_weights.md) | [Pondérations spatiales](super-sql/statistiques/weights.md) |
| poser la même question pour une catégorie (défavorisé ou non) ou pour deux variables | [geo_joincount](super-sql/operators/geo_joincount.md), [geo_lee](super-sql/operators/geo_lee.md) | [Autocorrélation spatiale](super-sql/statistiques/autocorrelation.md) |
| trouver des points chauds | [geo_gi_star](super-sql/operators/geo_gi.md) | [Points chauds et taux](super-sql/statistiques/hotspots.md) |
| suivre l'évolution des points chauds d'une année à l'autre | [geo_emerging_hotspots](super-sql/operators/geo_emerging_hotspots.md) | [Points chauds et taux](super-sql/statistiques/hotspots.md) |
| comparer les taux de lieux peu peuplés | [geo_eb_rate](super-sql/operators/geo_eb_rate.md) | [Points chauds et taux](super-sql/statistiques/hotspots.md) |
| cartographier la densité des points | [geo_kde](super-sql/operators/geo_kde.md) | [Semis de points](super-sql/statistiques/points.md) |
| le centre d'un ensemble de points et sa dispersion | [geo_mean_center, geo_std_distance, geo_std_ellipse](super-sql/operators/geo_centrography.md) | [Semis de points](super-sql/statistiques/points.md) |
| vérifier si des points se regroupent davantage que ne le voudrait le hasard | [geo_clark_evans](super-sql/operators/geo_clark_evans.md), [geo_kest](super-sql/operators/geo_kest.md), [geo_quadrat_test](super-sql/operators/geo_quadrat_test.md) | [Semis de points](super-sql/statistiques/points.md) |
| savoir où les cas sont plus probables que les témoins (un type d'événement comparé à un autre) | [geo_relrisk](super-sql/operators/geo_relrisk.md) | [Semis de points](super-sql/statistiques/points.md) |
| regrouper des points en grappes | [geo_dbscan](super-sql/operators/geo_dbscan.md) | [Semis de points](super-sql/statistiques/points.md) |
| estimer une valeur là où aucune mesure n'a été prise | [geo_idw](super-sql/operators/geo_idw.md), [geo_krige_points](super-sql/operators/geo_krige.md), [geo_tps_points](super-sql/operators/geo_tps.md) | [Interpolation](super-sql/statistiques/interpolation.md) |
| voir à quel rythme une mesure varie avec la distance, avant de choisir une méthode | [geo_variogram](super-sql/operators/geo_variogram.md) | [Interpolation](super-sql/statistiques/interpolation.md) |
| comparer des méthodes d'interpolation sur les mêmes points | [geo_krige_cv, geo_idw_cv](super-sql/operators/geo_krige.md) | [Interpolation](super-sql/statistiques/interpolation.md) |
| ajuster une régression dont les pentes varient dans l'espace | [geo_gwr](super-sql/operators/geo_gwr.md) | [Modèles géographiquement pondérés](super-sql/statistiques/gw.md) |
| calculer des moyennes, des dispersions et des corrélations locales | [geo_gwss](super-sql/operators/geo_gwss.md) | [Modèles géographiquement pondérés](super-sql/statistiques/gw.md) |
| obtenir une valeur p à partir d'une cote z ou d'une statistique du khi-deux | [Les lois normale et du khi-deux](super-sql/functions/geo_norm.md) | [Statistique spatiale](super-sql/statistiques/intro.md) |

## Écrire en sortie {#write-out}

| Je veux… | J'emploie | Pour comprendre |
|---|---|---|
| écrire du GeoJSON pour une carte ou une page Web | `geo_untyped`, [st_asgeojson](super-sql/functions/st_output.md) | [Migrer vers la 2.0](migration-2.0.md#what-the-constructors-return) |
| écrire du WKT, du KML, du SVG ou une tuile vectorielle | [WKT, SVG, KML, GML, Geohash](super-sql/functions/st_formats.md), [geo_asmvt](super-sql/operators/geo_formats.md) | [Formats de fichiers](super-sql/preparer/formats.md) |

Chaque nouvelle fonction et chaque nouvel opérateur seront ajoutés à cette page. Le [Glossaire](glossary.md) définit
les termes du domaine ; [Différences avec PostGIS](postgis.md) donne le nom PostGIS de chaque entrée.
