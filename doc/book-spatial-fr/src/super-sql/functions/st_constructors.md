# st_* constructeurs {#st_-constructors}

*Fonctions*

Construire des géométries ; les fonctions relatives au SRID

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre). Les exemples s'exécutent
dans le dossier `lib/`. Les arguments acceptent une géométrie sous forme GeoJSON ou typée (voir [Types](../types.md)
et [Requêtes sur les géométries typées](../typed-geometries.md)). Les noms s'écrivent en minuscules seulement
(`st_area`, et non `ST_Area`), car les fonctions définies par l'utilisateur sont sensibles à la casse en SuperSQL.

Ces fonctions construisent des géométries à partir de nombres ou d'autres géométries. Depuis la version 2.0, les
constructeurs qui prennent des nombres ou du texte (`st_geomfromgeojson`, `st_point`, `st_makepoint`,
`st_makeenvelope`) renvoient la forme typée. Ceux qui prennent une géométrie (`st_makeline`, `st_makepolygon`,
`st_multi`, `st_setsrid`) renvoient la forme de leur argument (voir
[Ce que renvoient les constructeurs](../../migration-2.0.md#what-the-constructors-return)). Aucune géométrie ne porte
de SRID : les coordonnées sont une longitude et une latitude en degrés. `st_setsrid` renvoie donc son entrée telle
quelle, et `st_srid` renvoie 4326 par convention, même pour des coordonnées que [st_transform](st_transform.md) a
converties dans un autre système.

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

Analyse le texte d'un objet géométrique GeoJSON, de l'un des sept types, de `Point` à `GeometryCollection`. Une Feature
ou une FeatureCollection n'est pas une géométrie et produit une erreur : extrayez d'abord son membre `geometry`. Il est
inutile d'analyser un fichier GeoJSON lu par `super` : ses géométries sont déjà des valeurs. La fonction vérifie le
texte comme `geo_typed` vérifie une géométrie. Un `type` inconnu, des coordonnées de mauvaise profondeur ou un texte qui
n'est pas une valeur produisent une erreur `{message, on}`. Le résultat est typé, avec des coordonnées en `float64`
(`[-71,46]` devient `[-71.,46.]`).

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

Construit le point de longitude `x` et de latitude `y`, en `float64`. La longitude figure en premier, comme en GeoJSON.
Des arguments inversés produisent, sans erreur, un point valide situé ailleurs sur la Terre (voir
[Hypothèse clé : l'ordre des coordonnées](../../geospatial/coordinates.md)). Pour des données lues dans l'ordre
inverse, voir [st_flipcoordinates](st_editors.md#st_flipcoordinates).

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

Construit le rectangle défini par ces bornes. Son anneau suit l'ordre de PostGIS : (xmin ymin), (xmin ymax), (xmax
ymax), (xmax ymin), (xmin ymin).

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

Construit le segment qui va du point `a` au point `b`.

Différence avec PostGIS : la fonction n'accepte que deux points, alors que PostGIS accepte aussi des lignes et offre
une forme d'agrégat.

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

Construit le polygone sans trou dont l'anneau extérieur est la ligne fermée `ring`. Un anneau est fermé quand sa
dernière position répète la première ; un triangle exige donc au moins quatre positions. Comme dans PostGIS et
[st_polygon](st_collections.md#st_polygon), une ligne non fermée ou de moins de quatre positions produit une erreur,
car le polygone obtenu aurait une superficie erronée. La fonction n'effectue aucune autre vérification : un anneau
qui se recoupe donne tout de même un polygone (voir
[Ce qui rend un polygone valide](../../geospatial/adm-values.md#what-makes-a-polygon-valid)).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_makepolygon({type:'LineString',coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}
```

Sans sa dernière position, le même triangle produit une erreur :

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

Renvoie la géométrie sous forme de collection : un `Point` devient un `MultiPoint`, une `LineString` une
`MultiLineString` et un `Polygon` un `MultiPolygon`. Une collection est renvoyée telle quelle.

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

Renvoie `g` inchangée, puisque les géométries de l'extension ne portent pas de SRID.

Différence avec PostGIS : la fonction ignore le SRID. `st_setsrid` ne déclare aucun système et ne convertit pas les
coordonnées : `st_setsrid(g, 32198)` ne projette pas `g`, et une géométrie exprimée dans la conique conforme de Lambert
du Québec reste en mètres après `st_setsrid(g, 4326)`. Les fonctions interprètent une géométrie d'après ses seuls
nombres (voir [Dans quel système est une géométrie ?](../../geospatial/coordinates.md#which-system-is-a-geometry-in)).
Pour convertir les coordonnées, employez [st_transform](st_transform.md). D'autres projections sont envisagées et
seront ajoutées progressivement, par ordre de priorité : voir
[Projections prises en charge](st_transform.md#supported-projections).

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

Renvoie toujours 4326, car la géométrie ne porte pas son système de référence de coordonnées, pas même après un
`st_transform`.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_srid(st_point(-71.2, 46.8))"
```
```mdtest-output
4326
```

## En SQL {#in-sql}

Les mêmes fonctions s'emploient dans une requête SQL. Sur ce fichier :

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

- [Accesseurs](st_accessors.md) et [Sortie en texte](st_output.md)
- La figure des quatre genres et de leurs valeurs typées : [Les géométries comme valeurs de l'ADM](../../geospatial/adm-values.md)
- [Les genres de géométrie sous forme typée](st_accessors.md#the-kinds-of-geometry-typed)
- PostGIS : [Geometry Constructors](https://postgis.net/docs/reference.html#Geometry_Constructors)
