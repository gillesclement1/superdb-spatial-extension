# Fonctions {#functions}

La bibliothèque déclare des [fonctions](https://superdb.org/super-sql/declarations/functions.html) scalaires
SuperSQL : les fonctions `st_*`, qui portent le nom de leur équivalent PostGIS, et quelques fonctions auxiliaires
`geo_*`. Une fonction traite une valeur à la fois ; elle s'emploie donc partout où une expression est admise :
`values`, `where`, `SELECT` ou une condition de jointure. Pour traiter des couches entières, préférez les
[opérateurs](../operators/intro.md).

Les fonctions calquées sur PostGIS se trouvent dans `st.spq` et `st-extra.spq` ; quelques autres, dans
`geo-formats.spq`, `geo-hull.spq`, `geo-lines.spq` et `geo-compare.spq` (chaque page nomme son fichier). Avec
`import spatial`, elles sont toutes disponibles ; le package `postgis` leur redonne en plus leur nom PostGIS
(`postgis.st_area`, …).

En longitude et en latitude, les fonctions calculent sur l'ellipsoïde WGS 84 : les superficies s'expriment en mètres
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

Dans `st.spq` :

| Catégorie | Fonctions |
|---|---|
| [Constructeurs](st_constructors.md) | `spatial.geomfromgeojson`, `spatial.point`, `spatial.makepoint`, `spatial.makeenvelope`, `spatial.makeline`, `spatial.makepolygon`, `spatial.multi`, `spatial.setsrid`, `spatial.srid` |
| [Accesseurs](st_accessors.md) | `spatial.x`, `spatial.y`, `spatial.geometrytype`, `spatial.dimension`, `spatial.isempty`, `spatial.npoints`, `spatial.numgeometries`, `spatial.geometryn`, `spatial.exteriorring`, `spatial.numinteriorrings`, `spatial.interiorringn`, `spatial.pointn`, `spatial.startpoint`, `spatial.endpoint`, `spatial.isclosed` |
| [Éditeurs](st_editors.md) | `spatial.force2d`, `spatial.flipcoordinates`, `spatial.reverse_geom` |
| [Rectangle englobant](st_bbox.md) | `spatial.xmin`, `spatial.ymin`, `spatial.xmax`, `spatial.ymax`, `spatial.envelope`, `spatial.expand` |
| [Mesures](st_measures.md) | `spatial.area`, `spatial.length`, `spatial.perimeter`, `spatial.distance`, `spatial.distancespheroid`, `spatial.dwithin` |
| [Azimut et projection](st_azimuth.md) | `spatial.azimuth`, `spatial.project` |
| [Centroïde](st_centroid.md) | `spatial.centroid` |
| [Prédicats](st_predicates.md) | `spatial.intersects`, `spatial.disjoint`, `spatial.contains`, `spatial.within`, `spatial.covers`, `spatial.coveredby`, `spatial.containsproperly`, `spatial.relatematch` |
| [Sortie en texte](st_output.md) | `spatial.astext`, `spatial.asgeojson`, `spatial.asgeojson_digits` |

Dans `st-extra.spq` (avec `st.spq`) :

| Catégorie | Fonctions |
|---|---|
| [Projections](st_transform.md) | `spatial.transform` (WGS 84, NAD83, Web Mercator, conique conforme de Lambert du Québec, fuseaux MTM 3 à 10, fuseaux UTM ; d'autres à venir, voir [Projections prises en charge](st_transform.md#supported-projections)) |
| [Collections et emprise](st_collections.md) | `spatial.polygon`, `spatial.collect_geom`, `spatial.collect_geom_array`, `spatial.extent`, `spatial.numpoints` |
| [Distance sur la sphère et point le plus proche](st_closest.md) | `spatial.distancesphere`, `spatial.closestpoint`, `spatial.shortestline` |
| [Référencement linéaire](st_linear_referencing.md) | `spatial.lineinterpolatepoint`, `spatial.linesubstring` |
| [Affinités, grille et découpage](st_affine.md) | `spatial.snaptogrid`, `spatial.snaptogrid_xy`, `spatial.snaptogrid_origin`, `spatial.translate`, `spatial.scale`, `spatial.rotate`, `spatial.rotate_origin`, `spatial.affine`, `spatial.clipbybox2d` |
| [WKT, SVG, KML, GML, Geohash](st_formats.md) | `spatial.geomfromtext`, `spatial.geomfromewkt`, `spatial.asewkt`, `spatial.assvg`, `spatial.assvg_opts`, `spatial.askml`, `spatial.askml_digits`, `spatial.asgml`, `spatial.asgml_digits`, `spatial.geohash`, `spatial.geohash_n`, `spatial.pointfromgeohash`, `spatial.pointfromgeohash_n` |

## Fonctions geo_* {#geo_-functions}

Ces fonctions auxiliaires scalaires s'emploient seules ou avec les [opérateurs](../operators/intro.md).

| Catégorie | Fonctions | Bibliothèque |
|---|---|---|
| [Forme typée et forme GeoJSON](geo_types.md) | `spatial.typed`, `spatial.untyped`, `spatial.typed_as`, `spatial.typed_feature`, `spatial.untyped_feature`, `spatial.typed_collection`, `spatial.untyped_collection`, `spatial.kindof`, `spatial.coords`, `spatial.parts`, `spatial.foreign` | `geo-types.spq` |
| [Géodésie](geo_geodesy.md) | `spatial.geodesic`, `spatial.edge_area`, `spatial.edge_area_short` | `geo.spq` |
| [Outils pour les polygones](geo_geometry.md) | `spatial.to_multipolygon`, `spatial.bbox` | `geo.spq` |
| [Prédicats DE-9IM](geo9_predicates.md) | `spatial.im_intersects`, `spatial.im_disjoint`, `spatial.im_touches`, `spatial.im_overlaps`, `spatial.im_equals`, `spatial.im_within`, `spatial.im_contains`, `spatial.im_covers`, `spatial.im_coveredby`, `spatial.im_containsproperly` | `geo-de9im.spq` |
| [spatial.from_geoarrow](geo_from_geoarrow.md) | `spatial.from_geoarrow` | `geoarrow.spq` |
| [La loi normale](geo_norm.md) | `spatial.norm_cdf`, `spatial.norm_sf`, `spatial.norm_p2` | `geo-stats.spq` |
| [Médiane, grille carrée, points aléatoires](st_points.md) | `spatial.geometricmedian`, `spatial.geometric_median`, `spatial.generatepoints` | `geo-points.spq` |

## Fonctions d'agrégation {#aggregate-functions}

La bibliothèque n'en déclare aucune pour l'instant, car SuperSQL ne permet pas encore de définir de nouvelles fonctions
d'agrégation. Appliquez plutôt les [fonctions d'agrégation](https://superdb.org/super-sql/aggregates/intro.html) de
SuperSQL aux valeurs que renvoient les fonctions. Vous obtenez par exemple l'emprise d'une couche avec le `min` et le
`max` des rectangles englobants que renvoie `spatial.bbox`. Pour [spatial.collect_geom_array et spatial.extent](st_collections.md),
rassemblez les géométries d'un groupe dans un tableau.
