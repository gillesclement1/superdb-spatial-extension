# Opérateurs {#operators}

Les opérateurs `geo_*` sont des [opérateurs](https://superdb.org/super-sql/declarations/operators.html) SuperSQL
déclarés par la bibliothèque. Chacun constitue une étape d'un pipeline de traitement et transforme un flux de lignes en
un autre flux : le moteur d'exécution vectorisée de SuperDB traite ainsi des couches entières en bloc. Chaque page
décrit la structure des lignes en entrée et en sortie (voir [Types](../types.md)), indique les fichiers de la
bibliothèque à inclure et donne l'équivalent PostGIS.

Les opérateurs qui mettent des couches en relation lisent des tables préparées dans une base de données SuperDB (voir
[Requêtes](../queries.md#queries-on-files-queries-on-a-database)).

Les pages des opérateurs qui mesurent des couches ou les mettent en relation s'ouvrent sur un tableau **En un coup
d'œil** : unités, hypothèse sur les coordonnées, cas limites, limites et pages connexes. La section
[Comment une page de référence est organisée](../functions/intro.md#how-a-reference-page-is-organized) décrit ce
tableau.

| Opérateur | Équivalent PostGIS | |
|---|---|---|
| [geo_prepare, geo_prepare_locate, geo_prepare_area, geo_prepare_lines, geo_prepare_valid](geo_prepare.md) | `CREATE INDEX … USING GIST` | préparer une couche sous forme de tables de la base de données |
| [geo_locate](geo_locate.md) | `ST_Intersects`, `ST_Contains` (point, polygone) | polygones contenant chaque point |
| [geo_contacts, geo_relate](geo_relate.md) | `ST_Intersects`, `ST_Within` (polygone, polygone) | intersection et inclusion de paires de polygones |
| [geo_de9im_staged, geo_de9im](geo_de9im.md) | `ST_Relate`, `ST_Touches`, `ST_Overlaps`, … | matrice DE-9IM de paires de polygones |
| [geo_crossings, geo_intersection_area, geo_area_shares, geo_length_in](geo_intersection_area.md) | `ST_Area(ST_Intersection(…))` | superficie des intersections, longueur des lignes dans des polygones |
| [geo_area](geo_area.md) | `ST_Area(geography)` | superficie géodésique de polygones |
| [geo_prepare_valid, geo_valid_pairs, geo_validate](geo_validate.md) | `ST_IsValid`, `ST_IsValidReason`, `ST_IsSimple` | validité de polygones |
| [geo_dp_*](geo_simplify.md) | `ST_Simplify`, `ST_CoverageSimplify` | simplification de Douglas-Peucker, qui préserve les frontières partagées |
| [geo_scan](geo_scan.md) | `ST_AsRaster`, `gdal_rasterize` | cellules de grille dont le centre se trouve dans chaque polygone |
| [geo_point_on_surface](geo_point_on_surface.md) | `ST_PointOnSurface` | un point à l'intérieur de chaque polygone |
| [geo_edge_rows, geo_near_boxes, geo_point_distance](geo_measures.md) | `ST_Distance(geography)` | distance entre des points et des polygones |
| [geo_polygons, geo_box_cells, geo_point_cells](geo_utilities.md) | `ST_Multi`, `Box2D`, GiST | normalisation, rectangles englobants, jointure sur une grille |
| [geo_geoarrow_rows](geo_geoarrow.md) | (chargement) | lecture de fichiers GeoParquet |
| [geo_weights_*, geo_spatial_lag](geo_weights.md) | aucun (R : `spdep::poly2nb`, `knn2nb`, `dnearneigh`, `nb2listw`, `lag.listw`) | pondérations spatiales dans une table, décalage spatial |
| [geo_moran, geo_lisa](geo_moran.md) | aucun (R : `spdep::moran.test`, `localmoran`) | I de Moran global et local |
| [geo_gi, geo_gi_star](geo_gi.md) | aucun (R : `spdep::localG`) | points chauds |
| [geo_eb_rate](geo_eb_rate.md) | aucun (R : `spdep::EBest`, `EBlocal`) | taux bayésiens empiriques |
| [geo_mean_center, geo_std_distance, geo_std_ellipse](geo_centrography.md) | `ST_Centroid` d'une collection, sans pondération (R : `aspace`) | centre, dispersion et orientation de points |
| [geo_kde, geo_kde_sum, geo_kde_bandwidth](geo_kde.md) | aucun (R : `spatstat::density.ppp`) | densité par noyau |
| [geo_clark_evans](geo_clark_evans.md) | aucun (R : `spatstat::clarkevans.test`) | indice du plus proche voisin |
| [geo_square_grid](../functions/st_points.md#geo_square_grid) | `ST_SquareGrid` | grille carrée sur une géométrie |

Chaque nom de ces pages désigne un opérateur (`op`), c'est-à-dire une étape d'un pipeline. Les fonctions scalaires
auxiliaires `geo_*` et `geo9_*` qui les accompagnent sont des [fonctions](../functions/intro.md#geo_-functions). La
superposition spatiale et la construction d'anneaux, qui exigent plusieurs requêtes, sont des
[opérations en plusieurs étapes](../multi-step/intro.md).
