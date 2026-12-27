# Formes typée et GeoJSON {#typed-and-geojson-forms}

*Fonctions*

Faire passer une géométrie, une Feature ou une FeatureCollection de la forme GeoJSON à la forme typée et inversement, et lire le genre
et les parties d'une géométrie sous l'une ou l'autre forme

## Synopsis {#synopsis}

```
geo_typed(g geometry) -> geometry (typée)
geo_untyped(g geometry) -> geometry (GeoJSON)
geo_typed_as(g record, kind string) -> geometry (typée)
geo_typed_feature(f record) -> record
geo_untyped_feature(f record) -> record
geo_typed_collection(fc record) -> record
geo_untyped_collection(fc record) -> record
geo_kind(g geometry) -> string
geo_coords(g geometry) -> array
geo_parts(g geometry) -> [geometry]
geo_foreign(g geometry) -> record
```

Bibliothèque : `geo-types.spq`.  Équivalents dans PostGIS : aucun pour les formes (PostGIS a un seul type `geometry`) ;
`ST_GeometryType(geom)` et `ST_Dump(geom)` pour `geo_kind` et `geo_parts`.

## Description {#description}

Une géométrie a deux formes (voir [Requêtes sur les géométries typées](../typed-geometries.md)) : la forme GeoJSON, un enregistrement
dont le genre est la chaîne de son champ `type`, et la forme typée, une valeur d'un type nommé par genre (`Point` …
`GeometryCollection`), dont le genre est le nom de son type et dont les coordonnées sont des `float64`.  Chaque fonction de
l'extension accepte l'une ou l'autre forme.  `geo_typed` et `geo_untyped` font passer une géométrie de l'une à l'autre, et
`geo_foreign` lit les membres d'une géométrie que le GeoJSON ne définit pas (`crs`, …) ; la page
[Requêtes sur les géométries typées](../typed-geometries.md) les présente.  Cette page donne les autres.

Une valeur qui n'est pas une géométrie valide donne une erreur, `{message, on}`, jamais un plantage ; null donne null.

<a id="geo_typed_as"></a>`geo_typed_as(g, kind)` type une géométrie dont le genre est connu mais n'y est pas écrit : une
colonne d'un seul genre relue depuis Parquet ou Arrow (`{coordinates, bbox}` : aucun des deux formats ne garde de type nommé ni
d'union), ou un enregistrement construit à la main.  `kind` est un nom de type GeoJSON ; un `bbox` null est lu comme absent ; une géométrie
déjà typée revient telle quelle, avec son propre genre.

<a id="geo_typed_feature"></a>`geo_typed_feature(f)` type la géométrie d'une Feature GeoJSON (une géométrie null
reste null), garde `id`, `bbox`, `properties` et tous les autres membres à leur place, et retire le champ `type`
`"Feature"` ; un `properties` absent devient null.  Une Feature n'est pas un type nommé : SuperDB n'a pas de type pour « des
propriétés quelconques », donc le résultat est un simple enregistrement dont la `geometry` est typée.

<a id="geo_untyped_feature"></a>`geo_untyped_feature(f)` la réécrit : le champ `type:"Feature"` d'abord, puis
les membres dans leur ordre, la géométrie sous la forme GeoJSON.

<a id="geo_typed_collection"></a>`geo_typed_collection(fc)` type chaque entité d'une FeatureCollection, comme
`geo_typed_feature`, et garde ses autres membres ; si une entité n'est pas valide, le résultat est l'erreur de la première
de ces entités.

<a id="geo_untyped_collection"></a>`geo_untyped_collection(fc)` la réécrit, `type:"FeatureCollection"` d'abord
et chaque entité avec `type:"Feature"`.

<a id="geo_kind"></a>`geo_kind(g)` est le genre d'une géométrie, de `"Point"` à `"GeometryCollection"`, sous l'une ou l'autre
forme : le champ `type` de la forme GeoJSON, le nom du type de la forme typée.  Une requête qui doit fonctionner sur les deux
formes interroge `geo_kind(g)`, jamais `g.type` (que la forme typée n'a pas).

<a id="geo_coords"></a>`geo_coords(g)` est le tableau `coordinates` d'une géométrie qui n'est pas une collection, sous l'une ou l'autre
forme ; une GeometryCollection donne une erreur qui renvoie à `geo_parts`.

<a id="geo_parts"></a>`geo_parts(g)` est le tableau des parties d'une géométrie, chacune sous la forme de `g` : les membres
d'une GeometryCollection, les points, les lignes ou les polygones d'un genre Multi, une géométrie simple comme un tableau d'elle-même.

Sur une couche typée de plusieurs genres, le vérificateur de types de SuperDB refuse un champ que seuls certains genres ont, comme
`coordinates` ; `geo_kind`, `geo_coords` et `geo_parts` ne lèvent jamais cette erreur (voir
[Le vérificateur de types et l'union des genres](../typed-geometries.md#the-type-checker-and-the-union-of-kinds)).

## Exemples {#examples}

---

Une colonne sans son champ `type`, typée comme LineString et comme MultiPoint (les deux genres partagent une même forme de
coordonnées, donc il faut préciser le genre) :

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_typed_as({coordinates:[[-71.3,46.8],[-71.2,46.9]]}, 'LineString'), geo_typed_as({coordinates:[[-71.3,46.8],[-71.2,46.9]]}, 'MultiPoint')"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[-71.3,46.8],[-71.2,46.9]]}::LineString
type MultiPoint={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[-71.3,46.8],[-71.2,46.9]]}::MultiPoint
```

---

Une Feature, typée, puis réécrite :

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_typed_feature({type:'Feature', id:7, geometry:{type:'Point', coordinates:[-71.2, 46.8]}, properties:{name:'Québec'}})"
super -I geo-types.spq -j -c "values geo_untyped_feature(geo_typed_feature({type:'Feature', id:7, geometry:{type:'Point', coordinates:[-71.2, 46.8]}, properties:{name:'Québec'}}))"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{id:7,geometry:{coordinates:[-71.2,46.8]}::Point,properties:{name:"Québec"}}
{"type":"Feature","id":7,"geometry":{"type":"Point","coordinates":[-71.2,46.8]},"properties":{"name":"Québec"}}
```

---

Une FeatureCollection, dont une entité n'a pas de géométrie, typée et réécrite ; puis une dont le point n'a qu'un seul
nombre, refusée :

```mdtest-command dir=lib
super -I geo-types.spq -j -c "values geo_untyped_collection(geo_typed_collection({type:'FeatureCollection', features:[{type:'Feature', geometry:{type:'Point', coordinates:[-71.2, 46.8]}, properties:null}, {type:'Feature', geometry:null, properties:{n:2}}]}))"
super -I geo-types.spq -s -c "values geo_typed_collection({type:'FeatureCollection', features:[{type:'Feature', geometry:{type:'Point', coordinates:[-71.2]}, properties:null}]})"
```
```mdtest-output
{"type":"FeatureCollection","features":[{"type":"Feature","geometry":{"type":"Point","coordinates":[-71.2,46.8]},"properties":null},{"type":"Feature","geometry":null,"properties":{"n":2}}]}
error({message:"geo_typed: not a valid Point",on:{type:"Point",coordinates:[-71.2]}})
```

---

Le genre, sous les deux formes, de null et d'un type que le GeoJSON ne définit pas :

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_kind({type:'MultiPolygon', coordinates:[]}), geo_kind(geo_typed({type:'LineString', coordinates:[[0,0],[1,1]]})), geo_kind(null), geo_kind({type:'Circle', coordinates:[0,0]})"
```
```mdtest-output
"MultiPolygon"
"LineString"
null
error({message:"geo_typed: unknown geometry type",on:{type:"Circle",coordinates:[0,0]}})
```

---

Les parties d'un MultiPoint, sous la forme de l'argument :

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_parts({type:'MultiPoint', coordinates:[[-71.2,46.8],[-71.1,46.9]]})"
super -I geo-types.spq -s -c "values geo_parts(geo_typed({type:'MultiPoint', coordinates:[[-71.2,46.8],[-71.1,46.9]]}))"
```
```mdtest-output
[{type:"Point",coordinates:[-71.2,46.8]},{type:"Point",coordinates:[-71.1,46.9]}]
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
[{coordinates:[-71.2,46.8]}::Point,{coordinates:[-71.1,46.9]}::Point]
```

## Voir aussi {#see-also}

- [Requêtes sur les géométries typées](../typed-geometries.md), [Types](../types.md), [Migrer vers la 2.0](../../migration-2.0.md)
- [st_geometrytype, st_numgeometries, st_geometryn](st_accessors.md) : les noms de PostGIS, qui acceptent aussi l'une ou l'autre forme
- [Les géométries comme valeurs de l'ADM](../../geospatial/adm-values.md), une première lecture
