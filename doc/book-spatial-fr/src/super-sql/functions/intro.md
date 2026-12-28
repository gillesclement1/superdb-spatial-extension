# Fonctions {#functions}

La bibliothèque déclare des [fonctions](https://superdb.org/super-sql/declarations/functions.html) scalaires
SuperSQL : les fonctions `st_*`, qui portent le nom de leur équivalent PostGIS, et quelques fonctions auxiliaires
`geo_*`. Une fonction traite une valeur à la fois ; elle s'emploie donc partout où une expression est admise :
`values`, `where`, `SELECT` ou une condition de jointure. Pour traiter des couches entières, préférez les
[opérateurs](../operators/intro.md).

Les fonctions `st_*` de `st.spq` requièrent `geo.spq`, `geo-rel.spq` et `st.spq` ; celles de `st-extra.spq`
requièrent les mêmes fichiers. Quelques autres se trouvent dans `geo-formats.spq`, `geo-hull.spq`, `geo-lines.spq` et
`geo-compare.spq`. Chaque page nomme ses fichiers, et `lib/DEPENDS` indique les dépendances de chacun. L'ordre des
options `-I` n'a pas d'importance.

En longitude et en latitude, les fonctions calculent sur l'ellipsoïde WGS 84 : les superficies s'expriment en mètres
carrés, les longueurs et les distances en mètres. En coordonnées projetées, elles calculent dans le plan, dans les
unités de la projection (voir [Comprendre les distances, les superficies et les unités](../../geospatial/units.md)).
Les prédicats donnent un résultat exact sur des coordonnées arrondies à 1e-7 degré.

## Comment une page de référence est organisée {#how-a-reference-page-is-organized}

Chaque page comprend un synopsis (la signature, ou les lignes en entrée et en sortie), une description, des exemples
accompagnés de leur résultat, des usages courants sur des données du Québec et des liens vers les pages voisines. Les
pages des mesures, des prédicats et des opérateurs qui mettent des couches en relation s'ouvrent en plus sur un
tableau **En un coup d'œil** :
- **Entrée** et **Sortie** : les genres de géométrie acceptés et le type renvoyé ;
- **Unités** : celles du résultat, en longitude et latitude comme en coordonnées projetées ;
- **Hypothèse sur les coordonnées** : ce que la fonction présume des coordonnées ;
- **Cas limites** : null, vide, invalide, point sur la frontière ;
- **Limites** : ce que la fonction ne vérifie pas ou ne traite pas ;
- **Voir aussi** : la fonction ou l'opérateur à employer à la place, et la page du parcours qui explique l'idée.

Les fonctions simples (accesseurs, constructeurs) se limitent au synopsis et aux exemples, qu'un tableau ne ferait
que répéter.

## Fonctions st_* {#st_-functions}

Dans `st.spq` :

| Catégorie | Fonctions |
|---|---|
| [Constructeurs](st_constructors.md) | `st_geomfromgeojson`, `st_point`, `st_makepoint`, `st_makeenvelope`, `st_makeline`, `st_makepolygon`, `st_multi`, `st_setsrid`, `st_srid` |
| [Accesseurs](st_accessors.md) | `st_x`, `st_y`, `st_geometrytype`, `st_dimension`, `st_isempty`, `st_npoints`, `st_numgeometries`, `st_geometryn`, `st_exteriorring`, `st_numinteriorrings`, `st_interiorringn`, `st_pointn`, `st_startpoint`, `st_endpoint`, `st_isclosed` |
| [Éditeurs](st_editors.md) | `st_force2d`, `st_flipcoordinates`, `st_reverse` |
| [Rectangle englobant](st_bbox.md) | `st_xmin`, `st_ymin`, `st_xmax`, `st_ymax`, `st_envelope`, `st_expand` |
| [Mesures](st_measures.md) | `st_area`, `st_length`, `st_perimeter`, `st_distance`, `st_distancespheroid`, `st_dwithin` |
| [Azimut et projection](st_azimuth.md) | `st_azimuth`, `st_project` |
| [Centroïde](st_centroid.md) | `st_centroid` |
| [Prédicats](st_predicates.md) | `st_intersects`, `st_disjoint`, `st_contains`, `st_within`, `st_covers`, `st_coveredby`, `st_containsproperly`, `st_relatematch` |
| [Sortie en texte](st_output.md) | `st_astext`, `st_asgeojson`, `st_asgeojson_digits` |

Dans `st-extra.spq` (avec `st.spq`) :

| Catégorie | Fonctions |
|---|---|
| [Projections](st_transform.md) | `st_transform` (WGS 84, NAD83, Web Mercator, conique conforme de Lambert du Québec, fuseaux MTM 3 à 10, fuseaux UTM ; d'autres à venir, voir [Projections prises en charge](st_transform.md#supported-projections)) |
| [Collections et emprise](st_collections.md) | `st_polygon`, `st_collect`, `st_collect_array`, `st_extent`, `st_numpoints` |
| [Distance sur la sphère et point le plus proche](st_closest.md) | `st_distancesphere`, `st_closestpoint`, `st_shortestline` |
| [Référencement linéaire](st_linear_referencing.md) | `st_lineinterpolatepoint`, `st_linesubstring` |
| [Affinités, grille et découpage](st_affine.md) | `st_snaptogrid`, `st_snaptogrid_xy`, `st_snaptogrid_origin`, `st_translate`, `st_scale`, `st_rotate`, `st_rotate_origin`, `st_affine`, `st_clipbybox2d` |
| [WKT, SVG, KML, GML, Geohash](st_formats.md) | `st_geomfromtext`, `st_geomfromewkt`, `st_asewkt`, `st_assvg`, `st_assvg_opts`, `st_askml`, `st_askml_digits`, `st_asgml`, `st_asgml_digits`, `st_geohash`, `st_geohash_n`, `st_pointfromgeohash`, `st_pointfromgeohash_n` |

## Fonctions geo_* {#geo_-functions}

Ces fonctions auxiliaires scalaires s'emploient seules ou avec les [opérateurs](../operators/intro.md).

| Catégorie | Fonctions | Bibliothèque |
|---|---|---|
| [Forme typée et forme GeoJSON](geo_types.md) | `geo_typed`, `geo_untyped`, `geo_typed_as`, `geo_typed_feature`, `geo_untyped_feature`, `geo_typed_collection`, `geo_untyped_collection`, `geo_kind`, `geo_coords`, `geo_parts`, `geo_foreign` | `geo-types.spq` |
| [Géodésie](geo_geodesy.md) | `geo_geodesic`, `geo_edge_area`, `geo_edge_area_short` | `geo.spq` |
| [Outils pour les polygones](geo_geometry.md) | `geo_to_multipolygon`, `geo_bbox` | `geo.spq` |
| [Prédicats DE-9IM](geo9_predicates.md) | `geo9_intersects`, `geo9_disjoint`, `geo9_touches`, `geo9_overlaps`, `geo9_equals`, `geo9_within`, `geo9_contains`, `geo9_covers`, `geo9_coveredby`, `geo9_containsproperly` | `geo-de9im.spq` |
| [geo_from_geoarrow](geo_from_geoarrow.md) | `geo_from_geoarrow` | `geoarrow.spq` |
| [La loi normale](geo_norm.md) | `geo_norm_cdf`, `geo_norm_sf`, `geo_norm_p2` | `geo-stats.spq` |
| [Médiane, grille carrée, points aléatoires](st_points.md) | `st_geometricmedian`, `geo_geometric_median`, `st_generatepoints` | `geo-points.spq` |

## Fonctions d'agrégation {#aggregate-functions}

La bibliothèque n'en déclare aucune pour l'instant, car SuperSQL ne permet pas encore de définir de nouvelles fonctions
d'agrégation. Appliquez plutôt les [fonctions d'agrégation](https://superdb.org/super-sql/aggregates/intro.html) de
SuperSQL aux valeurs que renvoient les fonctions. Vous obtenez par exemple l'emprise d'une couche avec le `min` et le
`max` des rectangles englobants que renvoie `geo_bbox`. Pour [st_collect_array et st_extent](st_collections.md),
rassemblez les géométries d'un groupe dans un tableau.
