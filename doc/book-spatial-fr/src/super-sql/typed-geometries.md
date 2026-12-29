# Requêtes sur les géométries typées {#queries-on-typed-geometries}

Dans l'extension (`geo-types.spq`), une géométrie prend l'une de deux formes :

- la forme GeoJSON, un enregistrement dont le genre figure sous forme de chaîne dans le champ `type` ;
- la forme typée, une valeur d'un type nommé par genre (`Point`, `MultiPoint`, `LineString`, `MultiLineString`,
  `Polygon`, `MultiPolygon`, `GeometryCollection`), sans champ `type` : le genre s'inscrit dans le type de la valeur,
  et chaque coordonnée est un `float64`.

Chaque fonction de `st.spq` accepte l'une ou l'autre forme. Lorsqu'elle calcule une géométrie à partir de son
argument, elle la renvoie sous la forme de cet argument. `spatial.typed` convertit la forme GeoJSON en forme typée, et
`spatial.untyped` effectue la conversion inverse, pour produire une sortie en GeoJSON.

## Conversion aller-retour avec GeoJSON {#from-geojson-and-back}

```mdtest-command dir=lib
super -s -c "import spatial values spatial.typed({type:'Point',coordinates:[-71.2,46.8],crs:'EPSG:4326'})"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-71.2,46.8],foreign?:{crs:"EPSG:4326"}::any}::spatial.Point
```

Une géométrie GeoJSON peut porter d'autres membres que `type`, `coordinates`, `geometries` et `bbox` : ce sont les
« membres étrangers » du RFC 7946, comme `crs`. L'extension les conserve tels quels dans le champ facultatif
`foreign`, un enregistrement de type `any` (le type le plus général de SuperDB, `super(all)`). Chaque géométrie conserve
ainsi ses propres membres et leurs types. Le champ est absent lorsque la géométrie n'a aucun membre étranger.
`spatial.untyped` rétablit ces membres à leur emplacement d'origine :

```mdtest-command dir=lib
super -j -c "import spatial values spatial.untyped(spatial.typed({type:'Point',coordinates:[-71.2,46.8],crs:'EPSG:4326'}))"
```
```mdtest-output
{"type":"Point","coordinates":[-71.2,46.8],"crs":"EPSG:4326"}
```

et `spatial.foreign` les lit directement, sous l'une ou l'autre forme ; la fonction renvoie `{}` en l'absence de membre
étranger. Sur une valeur de type `any`, l'accès à un champ passe par `under`, opération qu'effectue `spatial.foreign` :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.foreign(spatial.typed({type:'Point',coordinates:[-71.2,46.8],crs:'EPSG:4326'})).crs"
```
```mdtest-output
"EPSG:4326"
```

`spatial.typed_feature` et `spatial.typed_collection` typent les géométries d'une Feature ou d'une FeatureCollection, et
conservent tels quels leurs autres membres ; `spatial.untyped_feature` et `spatial.untyped_collection` rétablissent le champ
`type`. Une valeur qui n'est pas une géométrie valide produit une erreur, `{message, on}`, identique pour `spatial.typed` et
pour chaque fonction qui lit une géométrie.

## Le vérificateur de types et l'union des genres {#the-type-checker-and-the-union-of-kinds}

Sur une couche aux géométries typées, SuperDB connaît le type de la colonne : l'union des genres qu'elle contient. Son
vérificateur de types rejette alors l'accès à un champ que seuls certains genres possèdent, comme `coordinates`,
absent de `GeometryCollection` :

```mdtest-input layer.json
{"fid":1,"geometry":{"type":"Point","coordinates":[-71.2,46.8]}}
{"fid":2,"geometry":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.2,46.9]],"bbox":[-71.3,46.8,-71.2,46.9]}}
{"fid":3,"geometry":{"type":"GeometryCollection","geometries":[{"type":"Point","coordinates":[-71.25,46.85]},{"type":"Point","coordinates":[-71.1,46.7]}]}}
```

Une fois la couche typée et enregistrée (`super -o ~/typed.bsup
-c "import spatial values {fid, geometry:spatial.typed(geometry)}" ~/layer.json`), la requête
`super -s -c "values {fid, n:len(geometry.coordinates)}" ~/typed.bsup`
s'interrompt avant de lire la moindre ligne :

```text
no such field "coordinates": . applied to GeometryCollection in GeometryCollection|LineString|Point at line 1, column 29:
values {fid, n:len(geometry.coordinates)}
                            ~~~~~~~~~~~
```

Trois solutions permettent de lever cette restriction. La première consiste à vérifier d'abord le genre, dans un
filtre ou dans une condition : le vérificateur accepte alors le champ dans la branche où il existe.

```mdtest-command dir=lib
super -o ~/typed.bsup -c "import spatial values {fid, geometry:spatial.typed(geometry)}" ~/layer.json
super -s -c "import spatial where is(geometry, <spatial.Point>) | values {fid, x:geometry.coordinates[0]}" ~/typed.bsup
```
```mdtest-output
{fid:1,x:-71.2}
```

La deuxième consiste à employer les accesseurs : ils acceptent l'une ou l'autre forme et ne provoquent jamais
l'erreur du vérificateur.

| Fonction | Renvoie |
|---|---|
| `spatial.kindof(g)` | le genre, de `"Point"` à `"GeometryCollection"` (null si l'entrée est null) |
| `spatial.coords(g)` | les coordonnées d'une géométrie qui n'est pas une collection ; une erreur pour une collection |
| `spatial.parts(g)` | les parties, chacune sous la forme de `g` : les membres d'une collection, les points, lignes ou polygones d'un genre Multi, ou la géométrie simple elle-même |

La page [Forme typée et forme GeoJSON](functions/geo_types.md) en constitue la référence, avec `spatial.typed_as` et les
fonctions destinées aux Features.

```mdtest-command dir=lib
super -s -c "import spatial values {fid, kind:spatial.kindof(geometry), parts:len(spatial.parts(geometry)), first:spatial.coords(spatial.parts(geometry)[0])}" ~/typed.bsup
```
```mdtest-output
type "spatial.Position"=[float64]
{fid:1,kind:"Point",parts:1,first:[-71.2,46.8]::spatial.Position}
{fid:2,kind:"LineString",parts:1,first:[[-71.3,46.8]::spatial.Position,[-71.2,46.9]::spatial.Position]}
{fid:3,kind:"GeometryCollection",parts:2,first:[-71.25,46.85]::spatial.Position}
```

La troisième, applicable à une couche d'un seul genre, consiste à conserver un genre par table
(`spatial.to_multipolygon` pour des zones) : la colonne n'a alors qu'un seul type nommé, et ses champs se lisent
directement.

## Couches fusionnées {#fused-layers}

`fuse` attribue un type unique à toutes les lignes d'une couche. Un membre présent sur certaines lignes seulement (un
`bbox`, un `id`, un membre étranger) devient alors `missing` sur les autres. Sous l'une ou l'autre forme, l'extension
interprète un membre `missing` comme absent, jamais comme une erreur ni comme une valeur :

```mdtest-command dir=lib
super -j -c "import spatial fuse | values {fid, geometry:spatial.untyped(spatial.typed(geometry))}" ~/layer.json
```
```mdtest-output
{"fid":1,"geometry":{"type":"Point","coordinates":[-71.2,46.8]}}
{"fid":2,"geometry":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.2,46.9]],"bbox":[-71.3,46.8,-71.2,46.9]}}
{"fid":3,"geometry":{"type":"GeometryCollection","geometries":[{"type":"Point","coordinates":[-71.25,46.85]},{"type":"Point","coordinates":[-71.1,46.7]}]}}
```

## Parquet et Arrow {#parquet-and-arrow}

Parquet et Arrow ne connaissent ni les types nommés, ni les unions, ni le type `any` du champ `foreign`. Une géométrie
typée ne peut donc pas y être écrite, même si elle est dépourvue de membres étrangers.

```text
$ super -f parquet -o layer.parquet -c "import spatial values {fid:1, geometry:spatial.typed({type:'Point',coordinates:[1,2]})}"
parquetio: unsupported type: super(all)
```

Écrivez plutôt la forme GeoJSON (`spatial.untyped`), un genre par colonne, puis typez-la de nouveau à la lecture avec
`spatial.typed`. L'aller-retour conserve les coordonnées, la bbox et les membres étrangers de chaque ligne qui en possède.
La commande suivante effectue la conversion dans les deux sens en une seule exécution, Parquet servant de format
intermédiaire dans le pipeline :

```mdtest-command dir=lib
super -f parquet -c "import spatial values {fid:1, geometry:spatial.untyped(spatial.typed({type:'Polygon',coordinates:[[[0,0],[1,0],[1,1],[0,0]]],crs:'EPSG:4326'}))}" | super -s -c "import spatial values {fid, geometry:spatial.typed(geometry)}" -
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Polygon"={coordinates:[["spatial.Position"]],bbox?:"spatial.BBox",foreign?:super(all)}
{fid:1,geometry:{coordinates:[[[0.,0.],[1.,0.],[1.,1.],[0.,0.]]],foreign?:{crs:"EPSG:4326"}::any}::spatial.Polygon}
```

Un fichier Parquet ne comporte qu'un seul schéma. Les lignes dont les membres diffèrent doivent donc d'abord être
fusionnées (`fuse`), et un membre présent sur certaines lignes seulement, comme un membre étranger `crs` ou une
`bbox`, prend la valeur `null` sur les autres. L'extension conserve tel quel un membre étranger `null`, puisqu'elle
lit sa valeur sans la modifier ; elle interprète en revanche une bbox `null` comme absente :

```mdtest-command dir=lib
super -f parquet -c "import spatial values {fid:1, geometry:{type:'Point',coordinates:[1,2],crs:'EPSG:4326'}}, {fid:2, geometry:{type:'Point',coordinates:[3,4]}} | values {fid, geometry:spatial.untyped(spatial.typed(geometry))} | fuse" | super -j -c "import spatial values {fid, geometry:spatial.untyped(spatial.typed(geometry))}" -
```
```mdtest-output
{"fid":1,"geometry":{"type":"Point","coordinates":[1,2],"crs":"EPSG:4326"}}
{"fid":2,"geometry":{"type":"Point","coordinates":[3,4],"crs":null}}
```

Une colonne écrite sans son champ `type` (par un autre outil, ou par une version antérieure de l'extension) peut
être typée d'après son genre connu, avec `spatial.typed_as(g, kind)` ; là encore, une bbox `null` est interprétée comme
absente :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.typed_as({coordinates:[[[[0,0],[1,0],[1,1],[0,0]]]], bbox:null}, 'MultiPolygon')"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.MultiPolygon"={coordinates:[[["spatial.Position"]]],bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[[[[0.,0.],[1.,0.],[1.,1.],[0.,0.]]]]}::spatial.MultiPolygon
```
