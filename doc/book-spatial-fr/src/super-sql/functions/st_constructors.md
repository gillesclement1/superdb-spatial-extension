# st_* constructeurs {#st_-constructors}

*Fonctions*

construire des géométries, et les fonctions du SRID

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre).  Les exemples s'exécutent dans le
répertoire `lib/`.  Les géométries sont des valeurs GeoJSON ou typées ; l'une ou l'autre forme est acceptée en argument
(voir [Types](../types.md) et [Requêtes sur les géométries typées](../typed-geometries.md)) ; les noms s'écrivent
seulement en minuscules (`st_area`, pas `ST_Area`) : les fonctions utilisateur de SuperSQL sont sensibles à la casse.

Ces fonctions construisent des géométries à partir de nombres ou d'autres géométries.  Depuis la 2.0, les constructeurs
qui prennent des nombres ou du texte (`st_geomfromgeojson`, `st_point`, `st_makepoint`, `st_makeenvelope`) renvoient la
forme typée ; ceux qui prennent une géométrie (`st_makeline`, `st_makepolygon`, `st_multi`, `st_setsrid`) renvoient la
forme de leur argument (voir [Ce que renvoient les constructeurs](../../migration-2.0.md#what-the-constructors-return)).
Aucun SRID n'accompagne une géométrie : les coordonnées sont une longitude et une latitude en degrés, `st_setsrid` renvoie
son entrée, et `st_srid` renvoie 4326 par convention, même pour des coordonnées que [st_transform](st_transform.md) a
mises dans un autre système.

| Fonction | Renvoie |
|---|---|
| [`st_geomfromgeojson`](#st_geomfromgeojson) | geometry |
| [`st_point`](#st_point) | Point |
| [`st_makepoint`](#st_makepoint) | Point |
| [`st_makeenvelope`](#st_makeenvelope) | Polygon |
| [`st_makeline`](#st_makeline) | LineString |
| [`st_makepolygon`](#st_makepolygon) | Polygon |
| [`st_multi`](#st_multi) | geometry |
| [`st_setsrid`](#st_setsrid) | geometry |
| [`st_srid`](#st_srid) | int64 |

## st_geomfromgeojson {#st_geomfromgeojson}

```
st_geomfromgeojson(json string) -> geometry
```

PostGIS : `ST_GeomFromGeoJSON(text)`.

Analyse un objet géométrie GeoJSON donné sous forme de texte : l'un des sept types de géométrie, de `Point` à
`GeometryCollection`.  Une Feature ou une FeatureCollection n'est pas une géométrie et donne une erreur ; prenez d'abord
son membre `geometry`.  Un fichier GeoJSON lu par `super` n'a pas besoin d'être analysé : ses géométries sont déjà des valeurs.  Le texte est vérifié comme `geo_typed` vérifie une géométrie : un `type` inconnu, des coordonnées de la mauvaise profondeur, ou un texte qui n'est pas une valeur donnent une erreur, `{message, on}` ; le résultat est typé, ses coordonnées en `float64` (`[-71,46]` donne `[-71.,46.]`).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_geomfromgeojson('{\"type\":\"Point\",\"coordinates\":[-71.2,46.8]}')"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.2,46.8]}::Point
```

## st_point {#st_point}

```
st_point(x number, y number) -> Point
```

PostGIS : `ST_Point(x, y)`.

Un point de longitude `x` et de latitude `y`, en `float64` : la longitude d'abord, comme en GeoJSON.  Des arguments
inversés donnent un point valide ailleurs sur la Terre, sans erreur (voir
[Hypothèse clé : l'ordre des coordonnées](../../geospatial/coordinates.md)) ; pour des données lues dans l'autre ordre, voir
[st_flipcoordinates](st_editors.md#st_flipcoordinates).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_point(-71.2, 46.8)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.2,46.8]}::Point
```

## st_makepoint {#st_makepoint}

```
st_makepoint(x number, y number) -> Point
```

PostGIS : `ST_MakePoint(x, y)`.

Identique à `st_point`.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_makepoint(-71, 46)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.,46.]}::Point
```

## st_makeenvelope {#st_makeenvelope}

```
st_makeenvelope(xmin, ymin, xmax, ymax number) -> Polygon
```

PostGIS : `ST_MakeEnvelope(xmin, ymin, xmax, ymax)`.

Le rectangle de ces limites, son anneau dans l'ordre de PostGIS : (xmin ymin), (xmin ymax), (xmax ymax), (xmax ymin), (xmin ymin).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_makeenvelope(-71.3, 46.8, -71.2, 46.9)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
{coordinates:[[[-71.3,46.8],[-71.3,46.9],[-71.2,46.9],[-71.2,46.8],[-71.3,46.8]]]}::Polygon
```

## st_makeline {#st_makeline}

```
st_makeline(a Point, b Point) -> LineString
```

PostGIS : `ST_MakeLine(geom1, geom2)`.

Le segment qui va du point `a` au point `b`.

Différence avec PostGIS : deux points seulement (PostGIS prend aussi des lignes, et offre une forme d'agrégat).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_makeline(st_point(-71.3, 46.8), st_point(-71.2, 46.9))"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[-71.3,46.8],[-71.2,46.9]]}::LineString
```

## st_makepolygon {#st_makepolygon}

```
st_makepolygon(ring LineString) -> Polygon
```

PostGIS : `ST_MakePolygon(linestring)`.

Le polygone sans trou dont l'anneau extérieur est la ligne fermée `ring`.  Un anneau est fermé quand sa dernière position
répète la première, ce qui demande au moins quatre positions pour un triangle.  Une ligne qui n'est pas fermée, ou qui a
moins de quatre positions, est une erreur, comme dans PostGIS et [st_polygon](st_collections.md#st_polygon) : son
polygone aurait une superficie fausse.  L'anneau n'est pas vérifié davantage : un anneau qui se croise lui-même donne
tout de même un polygone (voir
[Ce qui rend un polygone valide](../../geospatial/adm-values.md#what-makes-a-polygon-valid)).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_makepolygon({type:'LineString',coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}
```

Le même triangle sans sa dernière position est une erreur :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_makepolygon({type:'LineString',coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9]]})"
```
```mdtest-output
error({message:"st_makepolygon: the line must be closed and have 4 positions or more",on:{type:"LineString",coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9]]}})
```

## st_multi {#st_multi}

```
st_multi(g geometry) -> geometry
```

PostGIS : `ST_Multi(geom)`.

La géométrie sous forme de collection : un `Point` devient un `MultiPoint`, une `LineString` une `MultiLineString`, un `Polygon` un `MultiPolygon` ; une collection est renvoyée telle quelle.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_multi(st_point(-71.2, 46.8))"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type MultiPoint={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[-71.2,46.8]]}::MultiPoint
```

## st_setsrid {#st_setsrid}

```
st_setsrid(g geometry, srid int) -> geometry
```

PostGIS : `ST_SetSRID(geom, srid)`.

Renvoie `g` inchangée : ici, les géométries ne portent pas de SRID.

Différence avec PostGIS : le SRID est ignoré.  `st_setsrid` ne déclare pas de système et ne convertit pas les coordonnées :
`st_setsrid(g, 32198)` ne rend pas `g` projetée, et une géométrie dans la conique conforme de Lambert du Québec reste en
mètres après `st_setsrid(g, 4326)`.  La façon dont les fonctions lisent une géométrie dépend de ses seuls nombres (voir
[Dans quel système est une géométrie?](../../geospatial/coordinates.md#which-system-is-a-geometry-in)) ; pour changer les
coordonnées, employez [st_transform](st_transform.md).  D'autres projections s'ajouteront peu à peu, par ordre de priorité : voir [Projections prises en charge](st_transform.md#supported-projections).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_setsrid(st_point(-71.2, 46.8), 4326)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.2,46.8]}::Point
```

## st_srid {#st_srid}

```
st_srid(g geometry) -> int64
```

PostGIS : `ST_SRID(geom)`.

Toujours 4326 : la géométrie ne porte pas son système (après `st_transform` non plus).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_srid(st_point(-71.2, 46.8))"
```
```mdtest-output
4326
```

## En SQL {#in-sql}

Les mêmes fonctions dans une requête SQL, sur ce fichier :

```mdtest-input places.json
{"id":1,"name":"square","g":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"id":2,"name":"road","g":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}}
{"id":3,"name":"stop","g":{"type":"Point","coordinates":[-71.25,46.85]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT id, st_srid(g) AS srid, st_multi(g).type AS multi FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,srid:4326,multi:"MultiPolygon"}
{id:2,srid:4326,multi:"MultiLineString"}
{id:3,srid:4326,multi:"MultiPoint"}
```

## Voir aussi {#see-also}

- [Accesseurs](st_accessors.md), [Sortie en texte](st_output.md) ; la figure des quatre genres et de leurs valeurs typées : [Les géométries comme valeurs de l'ADM](../../geospatial/adm-values.md) ; [Les genres de géométrie, typés](st_accessors.md#the-kinds-of-geometry-typed)
- PostGIS [Geometry Constructors](https://postgis.net/docs/reference.html#Geometry_Constructors)
