# Forme typée et forme GeoJSON {#typed-and-geojson-forms}

*Fonctions*

Convertir une géométrie, une Feature ou une FeatureCollection de la forme GeoJSON à la forme typée et inversement,
et lire le genre et les parties d'une géométrie sous l'une ou l'autre forme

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

Bibliothèque : `geo-types.spq`. Équivalents PostGIS : aucun pour les formes, puisque PostGIS ne connaît qu'un seul type
`geometry` ; `ST_GeometryType(geom)` et `ST_Dump(geom)` pour `geo_kind` et `geo_parts`.

## Description {#description}

Une géométrie peut prendre deux formes (voir [Requêtes sur les géométries typées](../typed-geometries.md)). Sous la
forme GeoJSON, c'est un enregistrement dont le genre est la chaîne de son champ `type`. Sous la forme typée, c'est une
valeur d'un type nommé d'après son genre (`Point` … `GeometryCollection`) : son genre est le nom de ce type, et ses
coordonnées sont des `float64`. Chaque fonction de l'extension accepte l'une ou l'autre forme. `geo_typed` et
`geo_untyped` convertissent une géométrie d'une forme à l'autre, et `geo_foreign` lit les membres étrangers d'une
géométrie, c'est-à-dire ceux que la norme GeoJSON ne définit pas (`crs`, …). La page [Requêtes sur les géométries
typées](../typed-geometries.md) présente ces trois fonctions ; la présente page décrit les autres.

Une valeur qui n'est pas une géométrie valide produit une valeur d'erreur, `{message, on}`, et n'interrompt jamais
la requête ; null donne null.

<a id="geo_typed_as"></a>`geo_typed_as(g, kind)` convertit en forme typée une géométrie dont le genre est connu
mais n'y est pas inscrit : une colonne d'un seul genre relue depuis Parquet ou Arrow (`{coordinates, bbox}`, car aucun
de ces deux formats ne conserve de type nommé ni d'union), ou un enregistrement construit manuellement. `kind` est un
nom de type GeoJSON. Un `bbox` null est traité comme absent, et une géométrie déjà typée revient telle quelle, avec son
propre genre.

<a id="geo_typed_feature"></a>`geo_typed_feature(f)` convertit en forme typée la géométrie d'une Feature GeoJSON
(une géométrie null reste null). La fonction conserve `id`, `bbox`, `properties` et tous les autres membres à leur
place, et retire le champ `type` `"Feature"` ; un `properties` absent devient null. Une Feature n'est pas un type nommé,
car SuperDB n'a pas de type pour « des propriétés quelconques » : le résultat est donc un simple enregistrement dont la
`geometry` est typée.

<a id="geo_untyped_feature"></a>`geo_untyped_feature(f)` fait l'opération inverse : elle écrit d'abord le champ
`type:"Feature"`, puis les membres dans leur ordre, avec la géométrie sous la forme GeoJSON.

<a id="geo_typed_collection"></a>`geo_typed_collection(fc)` convertit chaque entité d'une FeatureCollection, comme
`geo_typed_feature`, et conserve ses autres membres. Si des entités ne sont pas valides, le résultat est l'erreur de la
première d'entre elles.

<a id="geo_untyped_collection"></a>`geo_untyped_collection(fc)` fait l'opération inverse : elle écrit d'abord
`type:"FeatureCollection"`, puis chaque entité avec `type:"Feature"`.

<a id="geo_kind"></a>`geo_kind(g)` renvoie le genre d'une géométrie, de `"Point"` à `"GeometryCollection"`, sous
l'une ou l'autre forme : le champ `type` de la forme GeoJSON, ou le nom du type de la forme typée. Une requête qui
doit fonctionner sur les deux formes interroge donc `geo_kind(g)`, et jamais `g.type`, que la forme typée n'a pas.

<a id="geo_coords"></a>`geo_coords(g)` renvoie le tableau `coordinates` d'une géométrie qui n'est pas une
collection, sous l'une ou l'autre forme. Pour une GeometryCollection, elle produit une erreur qui renvoie à
`geo_parts`.

<a id="geo_parts"></a>`geo_parts(g)` renvoie le tableau des parties d'une géométrie, chacune sous la forme de `g` :
les membres d'une GeometryCollection, les points, les lignes ou les polygones d'un genre Multi, ou, pour une
géométrie simple, un tableau qui ne contient qu'elle.

Sur une couche typée qui mêle plusieurs genres, le vérificateur de types de SuperDB refuse un champ que seuls certains
genres possèdent, comme `coordinates`. `geo_kind`, `geo_coords` et `geo_parts` ne déclenchent jamais cette erreur (voir
[Le vérificateur de types et l'union des genres](../typed-geometries.md#the-type-checker-and-the-union-of-kinds)).

## Exemples {#examples}

---

Une colonne dépourvue de son champ `type`, convertie une fois en LineString et une fois en MultiPoint. Ces deux
genres partagent la même structure de coordonnées ; le genre doit donc être précisé :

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

Une Feature convertie en forme typée, puis réécrite en GeoJSON :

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

Une FeatureCollection dont une entité n'a pas de géométrie, convertie en forme typée puis réécrite ; une seconde
collection, dont le point ne comporte qu'une seule coordonnée, est refusée :

```mdtest-command dir=lib
super -I geo-types.spq -j -c "values geo_untyped_collection(geo_typed_collection({type:'FeatureCollection', features:[{type:'Feature', geometry:{type:'Point', coordinates:[-71.2, 46.8]}, properties:null}, {type:'Feature', geometry:null, properties:{n:2}}]}))"
super -I geo-types.spq -s -c "values geo_typed_collection({type:'FeatureCollection', features:[{type:'Feature', geometry:{type:'Point', coordinates:[-71.2]}, properties:null}]})"
```
```mdtest-output
{"type":"FeatureCollection","features":[{"type":"Feature","geometry":{"type":"Point","coordinates":[-71.2,46.8]},"properties":null},{"type":"Feature","geometry":null,"properties":{"n":2}}]}
error({message:"geo_typed: not a valid Point",on:{type:"Point",coordinates:[-71.2]}})
```

---

Le genre de géométries sous les deux formes, de null et d'un type que la norme GeoJSON ne définit pas :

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

Les parties d'un MultiPoint sont renvoyées sous la forme de l'argument :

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
- [st_geometrytype, st_numgeometries, st_geometryn](st_accessors.md) : les noms de PostGIS, qui acceptent aussi l'une ou l'autre forme
- [Les géométries comme valeurs de l'ADM](../../geospatial/adm-values.md), une première lecture
