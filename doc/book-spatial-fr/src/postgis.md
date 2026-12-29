# Différences avec PostGIS {#differences-with-postgis}

PostGIS constitue la référence du SQL spatial, et l'extension spatiale pour SuperDB reprend ses noms chaque fois
que possible. Les différences tiennent au [modèle de données algébrique](adm.md) (dans le livre de SuperDB :
[The Algebraic Data Model](https://superdb.org/adm.html)) et au moteur d'exécution vectorisée de SuperDB.

## En résumé {#in-short}

**Les géométries sont des valeurs ordinaires, et non un type de données spécialisé.** Une géométrie est une géométrie
GeoJSON lue comme un enregistrement SuperDB, par exemple
`{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}`, ou, depuis la version 2.0, les
mêmes coordonnées dans une valeur d'un type nommé (la forme typée). Les coordonnées sont la longitude et la latitude en
degrés (WGS 84). Les positions NAD83 sont lues comme des positions WGS 84, ce qui entraîne au Québec un écart d'au plus
1,5 m environ (voir [spatial.transform](super-sql/functions/st_transform.md)). Il n'y a pas de SRID : `spatial.setsrid` est sans
effet, et `spatial.srid` renvoie 4326. [`spatial.transform`](super-sql/functions/st_transform.md) convertit les positions vers les
projections employées au Québec, et inversement. Les mesures et les tests de point dans un polygone acceptent aussi des
coordonnées projetées : ils les reconnaissent à une coordonnée supérieure à 360 en valeur absolue, et les traitent dans
le plan, dans leurs unités (voir
[Dans quel système est une géométrie ?](geospatial/coordinates.md#which-system-is-a-geometry-in)). Les autres fonctions
attendent la longitude et la latitude. D'autres projections sont envisagées et seront ajoutées progressivement, par
ordre de priorité : voir [Projections prises en charge](super-sql/functions/st_transform.md#supported-projections).

**De nombreuses opérations sont des opérateurs de flux, et non des fonctions scalaires.** PostGIS écrit
`ST_Area(geom)` pour une valeur. L'extension emploie plutôt un opérateur comme
[`spatial.areas`](super-sql/operators/geo_area.md), qui transforme un flux de lignes `{pid, geometry}` en lignes
`{pid, a}`. C'est un [opérateur](https://superdb.org/super-sql/declarations/operators.html) défini par
l'utilisateur, qui prend place dans un [pipeline de traitement](https://superdb.org/super-sql/queries.html) SuperSQL à
côté des [opérateurs](https://superdb.org/super-sql/operators/intro.html) intégrés. Le travail que PostGIS confie à un
index GiST (trouver le polygone qui contient un point, les paires de polygones qui se touchent) repose ici sur des
jointures sur des clés de grille : le moteur d'exécution vectorisée traite ainsi en bloc chaque ligne de chaque
polygone.

**Certaines opérations exigent une base de données.** Les prédicats entre couches commencent par *préparer* chaque
couche sous forme de tables d'une [base de données SuperDB](https://superdb.org/database/intro.html) : arêtes,
bandes à plusieurs niveaux, rectangles englobants. Cette étape équivaut à la construction d'un index, une fois par
couche (voir [Les jeux de données préparés comme index spatial](#prepared-datasets-as-a-spatial-index)). Les requêtes
suivantes lisent ces tables.

**Les prédicats sont exacts sur une grille.** Les coordonnées sont arrondies à une grille de 1e-7 degré (environ
1 cm), sous forme d'entiers. Chaque test d'orientation se calcule alors exactement en `int64`. Un point situé sur
une frontière de la géométrie arrondie est donc reconnu comme tel ; en revanche, deux positions plus proches que le
pas de la grille peuvent se confondre. PostGIS calcule en virgule flottante binaire : ses résultats peuvent
différer quand un sommet se trouve exactement sur une arête en décimal, mais pas en binaire.

**Les mesures sont géodésiques.** En longitude et en latitude, les superficies, les longueurs et les distances se
calculent sur l'ellipsoïde WGS 84, comme avec le type `geography` de PostGIS, et non dans le plan des coordonnées :
les superficies en mètres carrés, les longueurs et les distances en mètres. En coordonnées projetées, elles se
calculent dans le plan, comme avec `geometry` dans ce SRID. Une différence demeure : pour la distance à une ligne ou
à un polygone, `spatial.distance` traite chaque arête comme un segment droit en longitude et en latitude, là où
`geography` suit une géodésique (voir [spatial.distance](super-sql/functions/st_measures.md#spatialdistance)). Les
prédicats, eux, calculent dans le plan en longitude et en latitude, comme PostGIS sur `geometry` avec le SRID 4326.
Il en va de même pour les fonctions qui opèrent dans le plan des coordonnées (rectangle englobant, `spatial.expand`,
transformations affines, `spatial.snaptogrid`) : elles reçoivent et renvoient des degrés. Les angles s'expriment en
radians.

## Les jeux de données préparés comme index spatial {#prepared-datasets-as-a-spatial-index}

Dans PostGIS, `CREATE INDEX … USING GIST (geom)` construit un R-tree des rectangles englobants, et le planificateur
de requêtes l'exploite automatiquement dès qu'une requête teste `ST_Intersects` ou `ST_Contains`. Les opérateurs de
préparation de l'extension ([spatial.prepare](super-sql/operators/geo_prepare.md), `spatial.prepare_locate`, `spatial.prepare_area`,
`spatial.prepare_valid`) jouent le même rôle, selon un autre principe :
- **une grille au lieu d'un arbre.** Les rectangles englobants, les arêtes et les bandes reçoivent des clés dans une
  grille à plusieurs niveaux. Les opérateurs trouvent les candidats par des jointures sur des clés égales, que SuperDB
  exécute comme des jointures par hachage sur des colonnes d'entiers ;
- **une géométrie déjà décomposée.** Chaque polygone est enregistré sous forme d'arêtes, découpées en cellules et
  en bandes, à coordonnées entières : les tests ultérieurs ne relisent aucune géométrie et n'effectuent aucune analyse
  syntaxique ;
- **aucune mise à jour automatique.** Ces tables sont des tables ordinaires, construites par une requête : après
  toute modification d'une couche, préparez-la de nouveau. Aucune étape n'est implicite non plus : la requête appelle
  elle-même l'opérateur qui les lit (`spatial.locate 'regions'`), là où PostGIS choisirait l'index pour un simple
  `JOIN … ON ST_Contains(…)`.

## Des fonctions scalaires aux noms de PostGIS {#scalar-functions-with-postgis-names}

Les [fonctions](super-sql/functions/intro.md) de `st.spq` et de `st-extra.spq` portent les noms de PostGIS :
constructeurs, accesseurs, éditeurs, rectangle englobant, mesures, azimut et projection, centroïde, prédicats, sortie
en texte ; projections pour le Québec, collections, points les plus proches, référencement linéaire,
transformations affines, entrée WKT, SVG, KML, GML et geohash. Nous avons fait les choix suivants :
- **minuscules seulement** (`spatial.area`, et non `ST_Area`), car les fonctions définies par l'utilisateur sont
  sensibles à la casse en SuperSQL ;
- **mesures en mètres et en mètres carrés**, comme PostGIS sur `geography` : `spatial.area`, `spatial.length`,
  `spatial.perimeter` et `spatial.distance` calculent sur l'ellipsoïde WGS 84, sans variante en degrés (en coordonnées
  projetées, elles calculent dans le plan, dans les unités de ces coordonnées) ;
- **le même nom, mais pas toujours le même comportement** : une fonction garde le nom de ce qu'elle calcule, mais
  elle peut accepter moins d'entrées. Les prédicats scalaires (`spatial.intersects`, `spatial.contains`, …) prennent un point
  et un point, ou un point et un polygone, là où PostGIS accepte n'importe quelle paire ;
- **des fonctions scalaires uniquement pour les opérations peu coûteuses** : une géométrie seule, ou un point
  comparé à une géométrie (coût linéaire en nombre d'arêtes). Les relations polygone × polygone, la validité, les
  intersections et la simplification restent des [opérateurs](super-sql/operators/intro.md) sur des tables ; les
  prédicats scalaires renvoient une erreur qui oriente vers eux ;
- **sortie en texte en deux dimensions** : `spatial.astext` et `spatial.asgeojson` abandonnent sans avertissement une
  troisième coordonnée, que PostGIS conserve ([Sortie en texte](super-sql/functions/st_output.md)).

Un prédicat scalaire fonctionne dans une jointure native :

```
from points | join (from regions) as {P, M} on spatial.within(P.p, M.g) | aggregate n:=count() by code:M.code
```

Toutefois, SuperDB exécute une jointure dont la condition n'est pas une égalité sous forme de boucle imbriquée :
chaque point est comparé à chaque polygone, et chaque test lit toutes les arêtes du polygone. Tester d'abord les
rectangles englobants réserve le test exact aux seules paires candidates, à condition de l'écrire comme une expression
conditionnelle (`<boxes> ? spatial.within(…) : false`, avec les rectangles englobants obtenus par
[spatial.bbox](super-sql/functions/geo_geometry.md#geo_bbox)) : le `and` vectoriel, lui, évalue ses deux côtés sur
chaque ligne. Pour des couches entières, [spatial.locate](super-sql/operators/geo_locate.md) joint plutôt sur des clés
de grille. [Joindre sur un prédicat spatial](joins.md) présente les mêmes requêtes dans PostGIS et dans SuperDB,
étape par étape.

## Correspondance {#correspondence}

| PostGIS | Extension |
|---|---|
| `CREATE INDEX … USING GIST` | [spatial.prepare, spatial.prepare_locate, spatial.prepare_area, spatial.prepare_lines, spatial.prepare_valid](super-sql/operators/geo_prepare.md) |
| `ST_Intersects`, `ST_Contains` (point, polygone), sur des couches entières | [spatial.locate](super-sql/operators/geo_locate.md) |
| `ST_Intersects`, `ST_Within` (polygone, polygone) | [spatial.contacts, spatial.relate](super-sql/operators/geo_relate.md) |
| `ST_Relate`, `ST_Touches`, `ST_Overlaps`, … (polygone, polygone) | [spatial.de9im_staged, spatial.de9im](super-sql/operators/geo_de9im.md), [geo9_*](super-sql/functions/geo9_predicates.md) |
| `ST_Area(ST_Intersection(…))`, `ST_Length(ST_Intersection(…))` | [spatial.crossings, spatial.intersection_area, spatial.area_shares, spatial.length_in](super-sql/operators/geo_intersection_area.md) |
| `ST_Area(geography)`, sur des couches entières | [spatial.areas](super-sql/operators/geo_area.md) |
| `ST_IsValid`, `ST_IsValidReason`, `ST_IsSimple` | [spatial.prepare_valid, spatial.valid_pairs, spatial.validate](super-sql/operators/geo_validate.md) |
| `ST_Simplify`, `ST_SimplifyPreserveTopology`, `ST_CoverageSimplify` | [spatial.dp_*](super-sql/operators/geo_simplify.md) |
| `ST_Intersection`, `ST_Difference`, `ST_Union`, `ST_SymDifference` (couches de polygones, en géométries) | [geo_overlay](super-sql/multi-step/geo_overlay.md) (en plusieurs étapes) |
| `ST_BuildArea`, `ST_Polygonize` | [geo_build](super-sql/multi-step/geo_build.md) (en plusieurs étapes) |
| `ST_Buffer` (extrémités et raccords arrondis, `quad_segs`) | [geo_buffer](super-sql/multi-step/geo_buffer.md) (en plusieurs étapes) |
| `ORDER BY geom <-> point LIMIT N` (KNN) | [spatial.knn, spatial.knn_others](super-sql/operators/geo_knn.md) |
| `ST_ClusterDBSCAN`, `ST_ClusterWithin` | [spatial.dbscan, spatial.cluster_within](super-sql/operators/geo_dbscan.md) |
| `ST_ClusterIntersecting`, `ST_ClusterIntersectingWin`, `ST_ClusterKMeans` | [spatial.cluster_intersecting, geo-kmeans.sh](super-sql/operators/geo_cluster.md) |
| `ST_VoronoiPolygons`, `ST_DelaunayTriangles` | [spatial.voronoi, spatial.delaunay](super-sql/operators/geo_voronoi.md) |
| `ST_HexagonGrid` avec un décompte par cellule | [spatial.hex_bin](super-sql/operators/geo_hex.md) |
| `ST_SquareGrid`, `ST_GeometricMedian`, `ST_GeneratePoints` (avec une graine) | [spatial.square_grid, spatial.geometricmedian, spatial.generatepoints](super-sql/functions/st_points.md) |
| aucun : pondérations spatiales, I de Moran, LISA (analytique et par permutation), C de Geary, comptages des jointures, L de Lee, IDW vers des lieux quelconques (PostGIS : vers une grille matricielle seulement), le variogramme et son ajustement, statistiques et régression géographiquement pondérées, points chauds émergents, Gi* de Getis-Ord, taux bayésiens empiriques, centrographie, densité par noyau, Clark-Evans, K et L de Ripley, test des quadrats (spdep, spatstat et aspace de R) | [Statistique spatiale](super-sql/statistiques/intro.md) |
| `ST_PointOnSurface` | [spatial.point_on_surface](super-sql/operators/geo_point_on_surface.md) |
| `ST_Distance(geography)`, des points aux polygones | [spatial.edge_rows, spatial.near_boxes, spatial.point_distance](super-sql/operators/geo_measures.md) |
| `ST_Distance(geography)`, deux points ; les calculs internes de `ST_Area(geography)` | [spatial.geodesic, spatial.edge_area](super-sql/functions/geo_geodesy.md) |
| `ST_Multi`, `Box2D` | [spatial.to_multipolygon, spatial.bbox](super-sql/functions/geo_geometry.md), [spatial.polygons](super-sql/operators/geo_utilities.md) |
| `shp2pgsql`, `ogr2ogr` (chargement) | [Formats de fichiers](super-sql/preparer/formats.md) (`ogr2ogr` vers GeoJSONSeq), [spatial.from_geoarrow](super-sql/functions/geo_from_geoarrow.md), [spatial.geoarrow_rows](super-sql/operators/geo_geoarrow.md) |
| `ST_GeomFromGeoJSON`, `ST_Point`, `ST_MakeEnvelope`, … | [Constructeurs](super-sql/functions/st_constructors.md) |
| `ST_X`, `ST_GeometryType`, `ST_NPoints`, … | [Accesseurs](super-sql/functions/st_accessors.md) |
| `ST_Force2D`, `ST_FlipCoordinates`, `ST_Reverse` | [Éditeurs](super-sql/functions/st_editors.md) |
| `ST_XMin`, `ST_Envelope`, `ST_Expand`, … | [Rectangle englobant](super-sql/functions/st_bbox.md) |
| `ST_Area`, `ST_Length`, `ST_Distance`, `ST_DWithin`, … | [Mesures](super-sql/functions/st_measures.md) |
| `ST_Azimuth`, `ST_Project` | [Azimut et projection](super-sql/functions/st_azimuth.md) |
| `ST_Centroid` | [Centroïde](super-sql/functions/st_centroid.md) |
| `ST_ConvexHull`, `ST_MinimumBoundingRadius`, `ST_MinimumBoundingCircle`, `ST_OrientedEnvelope`, `ST_MaximumInscribedCircle` | [Enveloppes et formes englobantes](super-sql/functions/st_hulls.md) |
| `ST_MakeValid` (polygones) | [geo_makevalid](super-sql/multi-step/geo_makevalid.md) |
| `ST_ConcaveHull` (sans trous) | [geo_concavehull](super-sql/multi-step/geo_concavehull.md) |
| `ST_Intersects`, `ST_Contains`, `ST_Covers`, … (un point et un point ou un polygone) | [Prédicats](super-sql/functions/st_predicates.md) |
| `ST_AsText`, `ST_AsGeoJSON` | [Sortie en texte](super-sql/functions/st_output.md) |
| `ST_Transform` (projections du Québec : EPSG 3857, 32198, 6622, 32183–32190, 2945–2952 ; UTM : 32601–32660, 32701–32760, 26901–26923, NAD83(CSRS) fuseaux 7N–22N) | [spatial.transform](super-sql/functions/st_transform.md) |
| `ST_Polygon`, `ST_Collect`, `ST_Extent`, `ST_NumPoints` | [Collections et emprise](super-sql/functions/st_collections.md) |
| `ST_DistanceSphere`, `ST_ClosestPoint`, `ST_ShortestLine` (un point et une géométrie) | [Distance sur la sphère et point le plus proche](super-sql/functions/st_closest.md) |
| `ST_HausdorffDistance`, `ST_FrechetDistance`, `ST_MaxDistance`, `ST_LongestLine` | [Comparer deux géométries](super-sql/functions/st_compare.md) |
| `ST_LineLocatePoint`, `ST_Segmentize`, `ST_Node`, `ST_Split` (lignes), `ST_LineMerge`, `ST_Subdivide` | [Lignes](super-sql/functions/st_lines.md) |
| `ST_AsBinary`, `ST_AsEWKB`, `ST_AsHEXEWKB`, `ST_GeomFromWKB`, `ST_GeomFromEWKB`, `ST_AsEncodedPolyline`, `ST_LineFromEncodedPolyline`, `ST_TileEnvelope`, `ST_AsMVTGeom` | [WKB, polylignes, tuiles vectorielles](super-sql/functions/st_binary.md) |
| `ST_AsMVT`, `ST_AsFlatGeobuf`, `ST_FromFlatGeobuf` | [spatial.asmvt, spatial.asflatgeobuf, spatial.fromflatgeobuf](super-sql/operators/geo_formats.md) |
| `geocode`, `normalize_address` (postgis_tiger_geocoder, États-Unis) | [spatial.geocode, spatial.address_parse](super-sql/operators/geo_geocode.md), pour le Québec |
| `ST_LineInterpolatePoint`, `ST_LineSubstring` | [Référencement linéaire](super-sql/functions/st_linear_referencing.md) |
| `ST_SnapToGrid`, `ST_Translate`, `ST_Scale`, `ST_Rotate`, `ST_Affine`, `ST_ClipByBox2D` | [Affinités, grille et découpage](super-sql/functions/st_affine.md) |
| `ST_GeomFromText`, `ST_GeomFromEWKT`, `ST_AsEWKT`, `ST_AsSVG`, `ST_AsKML`, `ST_AsGML`, `ST_GeoHash`, `ST_PointFromGeoHash` | [WKT, SVG, KML, GML, Geohash](super-sql/functions/st_formats.md) |

## Fonctionnalités non disponibles {#not-available}

L'extension ne prend pas en charge d'autres projections que celles employées au Québec et les fuseaux UTM.
`ST_Transform` prend en charge WGS 84, NAD83, NAD83(CSRS), Web Mercator, la conique conforme de Lambert du Québec, les
fuseaux MTM 3 à 10 et les fuseaux UTM, sans changement de référentiel géodésique ; d'autres projections sont envisagées
(voir [Projections prises en charge](super-sql/functions/st_transform.md#supported-projections)). L'entrée WKT et EWKT
est en revanche prise en charge par [`spatial.geomfromtext`](super-sql/functions/st_formats.md#spatialgeomfromtext).

Elle ne fournit pas non plus les fonctions qui construisent une nouvelle géométrie à partir d'autres géométries,
hormis la superposition spatiale de polygones et la zone tampon : `ST_Union` ou `ST_Intersection` n'existent pas comme
fonctions scalaires sur deux géométries, car les [opérations en plusieurs étapes](super-sql/multi-step/intro.md) opèrent
sur des couches entières.
