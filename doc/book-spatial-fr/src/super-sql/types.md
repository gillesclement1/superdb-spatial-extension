# Types {#types}

Tout ce que l'extension lit et écrit est une valeur SuperDB ordinaire,
dont SuperDB infère et vérifie le type (voir
[Les données spatiales dans le modèle de données algébrique](../adm.md)) ; ses seuls types
déclarés sont les types nommés des géométries (voir [Types nommés](#named-types)). Cette page donne les
types auxquels renvoient les synopsis des pages d'opérateurs et de fonctions.

## Géométries {#geometries}

Une géométrie a deux formes, et chaque fonction et chaque opérateur accepte l'une ou l'autre.

**La forme typée**, recommandée dans SuperDB : une valeur d'un type nommé
déclaré par `geo-types.spq`, dont le genre est dans le type lui-même, pas dans un
champ. Les constructeurs et les lecteurs la renvoient ; une couche enregistrée ainsi
occupe deux fois moins de mémoire pour des polygones :

| Type nommé | Définition |
|---|---|
| `Position`, `BBox` | `[float64]` |
| `Point` | `{coordinates:Position, bbox?:BBox, foreign?:any}` |
| `MultiPoint`, `LineString` | `{coordinates:[Position], bbox?:BBox, foreign?:any}` |
| `MultiLineString`, `Polygon` | `{coordinates:[[Position]], bbox?:BBox, foreign?:any}` |
| `MultiPolygon` | `{coordinates:[[[Position]]], bbox?:BBox, foreign?:any}` |
| `GeometryCollection` | `{geometries:[Geometry], bbox?:BBox, foreign?:any}` |
| `Geometry` | l'union des sept |

`bbox` est la boîte facultative de la géométrie ; `foreign` garde les autres
membres de l'objet GeoJSON (`crs`…), de sorte que l'aller-retour redonne
l'entrée. Voir [Types nommés](#named-types) et
[Requêtes sur les géométries typées](typed-geometries.md).

**La forme GeoJSON**, pour l'échange : un objet géométrie
[GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946), un
enregistrement avec une chaîne `type` et ses `coordinates`, tel que le transportent
les fichiers et les pages Web. `geo_typed` et `geo_untyped` passent d'une forme à l'autre. Dans
la forme GeoJSON, les noms employés dans les synopsis désignent ces types
d'enregistrements :

| Nom dans les synopsis | Type |
|---|---|
| `Point` | `{type:string,coordinates:[float64]}` |
| `MultiPoint` | `{type:string,coordinates:[[float64]]}` |
| `LineString` | `{type:string,coordinates:[[float64]]}` |
| `MultiLineString` | `{type:string,coordinates:[[[float64]]]}` |
| `Polygon` | `{type:string,coordinates:[[[float64]]]}` |
| `MultiPolygon` | `{type:string,coordinates:[[[[float64]]]]}` |
| `geometry` | n'importe lequel des types ci-dessus |

Une position est `[longitude, latitude]` en degrés, WGS 84. Une troisième valeur
(l'altitude) est acceptée, et les mesures l'ignorent ;
[st_force2d](functions/st_editors.md) la retire. Un polygone est un tableau
d'anneaux, l'anneau extérieur d'abord, puis ses trous ; chaque anneau est fermé (sa dernière
position répète la première). Le sens de parcours des anneaux n'a pas d'importance en
entrée.

Une `GeometryCollection`, `{type:"GeometryCollection",geometries:[…]}`, n'est
prise en charge que par quelques fonctions ; ses membres doivent être des géométries simples
(pas des collections) :

| Fonctions | Avec une GeometryCollection |
|---|---|
| entrée et sortie WKT, EWKT, WKB, KML, GML, SVG, FlatGeobuf ; `st_astext`, `st_asgeojson`, `st_geometrytype` | lue et écrite |
| `st_area`, `st_length`, `st_perimeter` | la somme sur les membres |
| `st_numgeometries`, `st_geometryn`, `st_npoints`, `st_isempty`, boîte englobante (`st_xmin`, …, `st_envelope`, `st_expand`), `st_geohash`, `st_force2d`, `st_flipcoordinates` | sur les membres |
| toutes les autres fonctions et tous les autres opérateurs (prédicats, `st_distance`, `st_centroid`, `st_transform`, …) | une erreur : séparez d'abord la collection en ses membres |

Comme certains genres partagent un type d'enregistrement (MultiPoint et LineString,
MultiLineString et Polygon), l'extension les distingue par le
champ `type`, comme le fait le GeoJSON.

Les entités sont des enregistrements avec un champ `geometry` et n'importe quels autres champs à côté,
par exemple `{name:string,geometry:Polygon}` : il n'y a pas d'enveloppe `properties`
à défaire une fois les entités GeoJSON lues comme des lignes.

## Lignes des opérateurs {#rows-of-the-operators}

Les opérateurs lisent et écrivent des lignes de quelques formes récurrentes :

| Ligne | Type | Employée par |
|---|---|---|
| un polygone d'une couche | `{layer:string,fid:int64,geometry:MultiPolygon}` | les opérateurs [geo_prepare](operators/geo_prepare.md) |
| un point à situer | `{pid:any,lon:float64,lat:float64}` | [geo_locate](operators/geo_locate.md) |
| une géométrie à mesurer | `{pid:any,geometry:Polygon\|MultiPolygon}` | [geo_area](operators/geo_area.md), [geo_point_on_surface](operators/geo_point_on_surface.md) |
| une paire de polygones | `{a:int64,b:int64,...}` | [geo_relate](operators/geo_relate.md), [geo_de9im_staged](operators/geo_de9im.md), [geo_intersection_area](operators/geo_intersection_area.md) |

`fid` identifie un polygone dans sa couche et doit y être unique ;
`pid` identifie un point ou une géométrie et peut être de n'importe quel type.
[geo_to_multipolygon](operators/geo_utilities.md) et
[geo_polygons](operators/geo_utilities.md) transforment une couche de polygones et de
multipolygones en multipolygones dotés d'un `fid`.

## Coordonnées de la grille {#grid-coordinates}

Les jeux de données préparés et les tests exacts emploient des coordonnées entières : la longitude
et la latitude en unités de 1e-7 degré, en `int64` (environ 1 cm). Les
tables sont décrites avec [geo_prepare](operators/geo_prepare.md).

## Précision {#precision}

Ce que « précis » veut dire pour l'extension, en un seul endroit. Trois notions se
confondent facilement :

| | Ce que c'est | Dans l'extension |
|---|---|---|
| **précision des coordonnées** | le plus petit pas avec lequel une position est calculée | les tests arrondissent les positions à 1e-7 degré : 1,1 cm nord-sud, 0,76 cm est-ouest à 46,8° N ; sur des coordonnées projetées, une puissance de 10 qui les garde sous 1e9 unités (le centimètre pour des mètres, jusqu'à 10 000 km) |
| **exactitude des tests** | si la même entrée donne toujours la même réponse, démontrable | sur les coordonnées arrondies, les prédicats, le point dans un polygone, la DE-9IM, la validité et la superposition calculent en entiers : un point sur une frontière y est trouvé chaque fois, quel que soit l'arrondi en virgule flottante de ses décimales |
| **exactitude des données** | à quel point le fichier est proche du terrain | elle vient de la source, pas de l'extension : un levé, une généralisation par le serveur, les 1,5 m entre NAD83(SCRS) et WGS 84 |

Conséquences de la grille : deux positions plus proches qu'un pas peuvent se confondre,
et un point à moins d'un demi-pas d'une frontière est déclaré sur elle. Un test
exact sur une frontière tracée 10 m à côté donne une réponse exacte à propos de la mauvaise
ligne.

Les mesures se font en virgule flottante : les superficies concordent avec GeographicLib à
1e-7 près en valeur relative, les longueurs et les distances avec `geod` de PROJ à environ 10 µm près
jusqu'à 2 800 km ([mesures st_*](functions/st_measures.md)). L'opérateur
[geo_point_distance](operators/geo_measures.md#geo_point_distance) échange de
l'exactitude contre de la vitesse : jusqu'à 1,3 m d'écart dans un rayon de 7 km. Les lecteurs qui arrondissent
(`digits` 7 de [geo_geoarrow_rows](operators/geo_geoarrow.md)) placent les
coordonnées sur la grille des tests.

## Matrices DE-9IM {#de-9im-matrices}

Une matrice [DE-9IM](https://en.wikipedia.org/wiki/DE-9IM) est une `string` de
neuf caractères (`F`, `0`, `1`, `2`), dans l'ordre de `ST_Relate`
de PostGIS, par exemple `"FF2F11212"` pour deux polygones qui se touchent. Les
prédicats `geo9_*` reçoivent une telle chaîne
(voir [geo_de9im_staged](operators/geo_de9im.md)) ; la façon de la lire est expliquée, avec un dessin, dans
[La matrice DE-9IM, pas à pas](../geospatial/relations.md#the-de-9im-matrix-step-by-step).

## Erreurs {#errors}

Une fonction qui ne sait pas traiter son entrée renvoie une
[valeur d'erreur](https://superdb.org/super-sql/types/error.html) dont le champ `on`
contient l'entrée, par exemple
`error({message:"st: unsupported geometry type",on:{type:"Circle",…}})`.
Une géométrie null donne `"st: null geometry"` avec les fonctions `st_*`. Les fonctions auxiliaires `geo_*`
([geo_bbox, geo_to_multipolygon](functions/geo_geometry.md)) renvoient plutôt null pour null, et les opérateurs
[geo_area](operators/geo_area.md) et [geo_point_on_surface](operators/geo_point_on_surface.md) ne donnent aucune ligne pour elle. Une géométrie vide a une
superficie et une longueur de 0, comme dans PostGIS ; quand une fonction n'a pas de valeur à
donner (la boîte englobante, la distance, le geohash), elle donne
`"st: empty geometry"`.

## Types nommés {#named-types}

Depuis la version 2.0, `geo-types.spq` déclare un type nommé par genre
(`Point`, `MultiPoint`, `LineString`, `MultiLineString`, `Polygon`,
`MultiPolygon`, `GeometryCollection`, et leur union `Geometry`), de sorte que
le genre fait partie du type de la valeur (voir
[L'étiquette et le type](../adm.md#the-tag-and-the-type)). Chaque fonction
accepte une géométrie dans la forme GeoJSON décrite plus haut ou dans la forme typée ;
[Requêtes sur les géométries typées](typed-geometries.md) montre la forme typée,
et [Migrer vers la 2.0](../migration-2.0.md) ce qui change.
