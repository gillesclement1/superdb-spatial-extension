# Requêtes sur les géométries typées {#queries-on-typed-geometries}

Une géométrie a deux formes dans l'extension (`geo-types.spq`) :

- la forme GeoJSON, un enregistrement dont le genre est la chaîne de son champ `type` ;
- la forme typée, une valeur d'un type nommé par genre (`Point`,
  `MultiPoint`, `LineString`, `MultiLineString`, `Polygon`, `MultiPolygon`,
  `GeometryCollection`), sans champ `type` : le genre est dans le type de la
  valeur, et chaque coordonnée est un `float64`.

Chaque fonction de `st.spq` accepte l'une ou l'autre forme, et une géométrie qu'elle calcule
à partir de son argument a la forme de cet argument. `geo_typed` transforme la
forme GeoJSON en forme typée, `geo_untyped` fait le chemin inverse, pour une sortie
en GeoJSON.

## Du GeoJSON et retour {#from-geojson-and-back}

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_typed({type:'Point',coordinates:[-71.2,46.8],crs:'EPSG:4326'})"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.2,46.8],foreign?:{crs:"EPSG:4326"}::any}::Point
```

Les membres d'une géométrie GeoJSON autres que `type`, `coordinates`,
`geometries` et `bbox` (les « membres étrangers » du RFC 7946, comme `crs`)
sont gardés dans le champ facultatif `foreign`, un enregistrement de ces membres tels
quels, de type `any` (le type le plus général de SuperDB, `super(all)`) : chaque géométrie garde
ses propres membres et leurs types. Le champ est absent quand il n'y en a aucun.
`geo_untyped` les remet à leur place :

```mdtest-command dir=lib
super -I geo-types.spq -j -c "values geo_untyped(geo_typed({type:'Point',coordinates:[-71.2,46.8],crs:'EPSG:4326'}))"
```
```mdtest-output
{"type":"Point","coordinates":[-71.2,46.8],"crs":"EPSG:4326"}
```

et `geo_foreign` les lit sur place, dans l'une ou l'autre forme (`{}` quand il n'y en a
aucun ; sur une valeur de type `any`, on atteint un champ par `under`, ce que
fait `geo_foreign`) :

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_foreign(geo_typed({type:'Point',coordinates:[-71.2,46.8],crs:'EPSG:4326'})).crs"
```
```mdtest-output
"EPSG:4326"
```

`geo_typed_feature` et `geo_typed_collection` typent les géométries d'une
Feature ou d'une FeatureCollection, et gardent leurs autres membres tels quels ;
`geo_untyped_feature` et `geo_untyped_collection` réécrivent le champ `type`.
Une valeur qui n'est pas une géométrie valide donne une erreur, `{message, on}`,
la même pour `geo_typed` et pour chaque fonction qui lit une géométrie.

## Le vérificateur de types et l'union des genres {#the-type-checker-and-the-union-of-kinds}

Sur une couche dont les géométries sont typées, SuperDB connaît le type de la colonne :
l'union des genres qu'elle contient. Son vérificateur de types refuse alors un champ que
seuls certains genres possèdent, comme `coordinates`, que `GeometryCollection`
n'a pas :

```mdtest-input layer.json
{"fid":1,"geometry":{"type":"Point","coordinates":[-71.2,46.8]}}
{"fid":2,"geometry":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.2,46.9]],"bbox":[-71.3,46.8,-71.2,46.9]}}
{"fid":3,"geometry":{"type":"GeometryCollection","geometries":[{"type":"Point","coordinates":[-71.25,46.85]},{"type":"Point","coordinates":[-71.1,46.7]}]}}
```

Une fois la couche typée et enregistrée (`super -I geo-types.spq -o ~/typed.bsup
-c "values {fid, geometry:geo_typed(geometry)}" ~/layer.json`), la requête
`super -s -c "values {fid, n:len(geometry.coordinates)}" ~/typed.bsup`
s'arrête avant de lire une seule ligne :

```text
no such field "coordinates": . applied to GeometryCollection in GeometryCollection|LineString|Point at line 1, column 29:
values {fid, n:len(geometry.coordinates)}
                            ~~~~~~~~~~~
```

Il y a trois façons de contourner l'obstacle. Demander d'abord le genre, dans un filtre ou dans une condition
(le vérificateur accepte le champ dans la branche où il existe) :

```mdtest-command dir=lib
super -I geo-types.spq -o ~/typed.bsup -c "values {fid, geometry:geo_typed(geometry)}" ~/layer.json
super -I geo-types.spq -s -c "where is(geometry, <Point>) | values {fid, x:geometry.coordinates[0]}" ~/typed.bsup
```
```mdtest-output
{fid:1,x:-71.2}
```

Ou employer les accesseurs, qui acceptent l'une ou l'autre forme et ne déclenchent jamais l'erreur
du vérificateur :

| Fonction | Donne |
|---|---|
| `geo_kind(g)` | le genre, de `"Point"` à `"GeometryCollection"` (null pour null) |
| `geo_coords(g)` | les coordonnées d'une géométrie qui n'est pas une collection ; une erreur pour une collection |
| `geo_parts(g)` | les parties, chacune dans la forme de `g` : les membres d'une collection, les points, lignes ou polygones d'un genre Multi, une géométrie simple telle quelle |

Leur référence, avec `geo_typed_as` et les fonctions pour les Features, se trouve à la page
[Formes typée et GeoJSON](functions/geo_types.md).

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values {fid, kind:geo_kind(geometry), parts:len(geo_parts(geometry)), first:geo_coords(geo_parts(geometry)[0])}" ~/typed.bsup
```
```mdtest-output
type Position=[float64]
{fid:1,kind:"Point",parts:1,first:[-71.2,46.8]::Position}
{fid:2,kind:"LineString",parts:1,first:[[-71.3,46.8]::Position,[-71.2,46.9]::Position]}
{fid:3,kind:"GeometryCollection",parts:2,first:[-71.25,46.85]::Position}
```

Ou, pour une couche d'un seul genre, garder un genre par table (`geo_to_multipolygon`
pour des zones) : la colonne est alors d'un seul type nommé, et ses champs se lisent
directement.

## Couches fusionnées {#fused-layers}

`fuse` donne un seul type aux lignes d'une couche ; un membre présent sur certaines lignes
seulement (un `bbox`, un `id`, un membre étranger) est `missing` sur les autres. L'extension
lit un membre `missing` comme absent, dans l'une ou l'autre forme, jamais comme une
erreur ni comme une valeur :

```mdtest-command dir=lib
super -I geo-types.spq -j -c "fuse | values {fid, geometry:geo_untyped(geo_typed(geometry))}" ~/layer.json
```
```mdtest-output
{"fid":1,"geometry":{"type":"Point","coordinates":[-71.2,46.8]}}
{"fid":2,"geometry":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.2,46.9]],"bbox":[-71.3,46.8,-71.2,46.9]}}
{"fid":3,"geometry":{"type":"GeometryCollection","geometries":[{"type":"Point","coordinates":[-71.25,46.85]},{"type":"Point","coordinates":[-71.1,46.7]}]}}
```

## Parquet et Arrow {#parquet-and-arrow}

Parquet et Arrow ne contiennent ni type nommé ni union, ni le type `any`
du champ `foreign` : une géométrie typée ne peut pas y être écrite, même
sans membres étrangers.

```text
$ super -I geo-types.spq -f parquet -o layer.parquet -c "values {fid:1, geometry:geo_typed({type:'Point',coordinates:[1,2]})}"
parquetio: unsupported type: super(all)
```

Écrivez plutôt la forme GeoJSON (`geo_untyped`), un genre par colonne, et
typez-la de nouveau à la lecture avec `geo_typed` : l'aller-retour garde les
coordonnées, la bbox et les membres étrangers de chaque ligne qui en a.
Les deux sens en une seule commande (Parquet dans le pipeline) :

```mdtest-command dir=lib
super -I geo-types.spq -f parquet -c "values {fid:1, geometry:geo_untyped(geo_typed({type:'Polygon',coordinates:[[[0,0],[1,0],[1,1],[0,0]]],crs:'EPSG:4326'}))}" | super -I geo-types.spq -s -c "values {fid, geometry:geo_typed(geometry)}" -
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
{fid:1,geometry:{coordinates:[[[0.,0.],[1.,0.],[1.,1.],[0.,0.]]],foreign?:{crs:"EPSG:4326"}::any}::Polygon}
```

Un fichier Parquet n'a qu'un schéma : les lignes dont les membres diffèrent doivent d'abord être
fusionnées (`fuse`), et un membre présent sur certaines lignes seulement, un membre étranger
comme `crs` ou une `bbox`, revient `null` sur les autres. Un membre
étranger `null` est gardé comme tel (sa valeur est lue telle quelle) ; une bbox `null` est
lue comme absente :

```mdtest-command dir=lib
super -I geo-types.spq -f parquet -c "values {fid:1, geometry:{type:'Point',coordinates:[1,2],crs:'EPSG:4326'}}, {fid:2, geometry:{type:'Point',coordinates:[3,4]}} | values {fid, geometry:geo_untyped(geo_typed(geometry))} | fuse" | super -I geo-types.spq -j -c "values {fid, geometry:geo_untyped(geo_typed(geometry))}" -
```
```mdtest-output
{"fid":1,"geometry":{"type":"Point","coordinates":[1,2],"crs":"EPSG:4326"}}
{"fid":2,"geometry":{"type":"Point","coordinates":[3,4],"crs":null}}
```

Une colonne écrite sans son champ `type` (par un autre outil, ou par une version antérieure
de l'extension) est typée selon son genre connu par
`geo_typed_as(g, kind)` ; une bbox `null` est prise pour absente :

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_typed_as({coordinates:[[[[0,0],[1,0],[1,1],[0,0]]]], bbox:null}, 'MultiPolygon')"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type MultiPolygon={coordinates:[[[Position]]],bbox?:BBox,foreign?:super(all)}
{coordinates:[[[[0.,0.],[1.,0.],[1.,1.],[0.,0.]]]]}::MultiPolygon
```
