# st_* sortie en texte {#st_-output-as-text}

*Fonctions*

Représentation textuelle des géométries en WKT ou en GeoJSON

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (incluez les quatre). Les exemples s'exécutent
dans le répertoire `lib/`. Les arguments acceptent une géométrie sous forme GeoJSON ou typée (voir [Types](../types.md)
et [Requêtes sur les géométries typées](../typed-geometries.md)). Les noms s'écrivent uniquement en minuscules
(`st_area`, et non `ST_Area`), car les noms des fonctions définies par l'utilisateur sont sensibles à la casse en
SuperSQL.

Ces fonctions sérialisent des géométries sous forme de texte. Pour lire le WKT, le WKB et d'autres formats, voir
[WKT, SVG, KML, GML, geohash](st_formats.md) et [la lecture du GeoParquet](../operators/geo_geoarrow.md).

| Fonction | Renvoie |
|---|---|
| [`st_astext`](#st_astext) | string |
| [`st_asgeojson`](#st_asgeojson) | string |
| [`st_asgeojson_digits`](#st_asgeojson_digits) | string |

Les usages courants ci-dessous lisent un petit fichier de géométries tracées à main levée : un lac et son île (un
trou), une municipalité formée de deux îles, une rivière et une station météorologique.

```mdtest-input formes.json
{"name":"Lac Saint-Charles","g":{"type":"Polygon","coordinates":[[[-71.39,46.90],[-71.37,46.90],[-71.36,46.93],[-71.38,46.94],[-71.39,46.90]],[[-71.38,46.915],[-71.375,46.915],[-71.375,46.92],[-71.38,46.92],[-71.38,46.915]]]}}
{"name":"Saint-François-de-l'Île-d'Orléans","g":{"type":"MultiPolygon","coordinates":[[[[-70.85,46.97],[-70.80,46.97],[-70.80,47.01],[-70.85,47.01],[-70.85,46.97]]],[[[-70.78,47.02],[-70.77,47.02],[-70.77,47.03],[-70.78,47.03],[-70.78,47.02]]]]}}
{"name":"Rivière Saint-Charles","g":{"type":"LineString","coordinates":[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}}
{"name":"Québec/Jean-Lesage station","g":{"type":"Point","coordinates":[-71.38,46.79]}}
```

## st_astext {#st_astext}

```
st_astext(g geometry) -> string
```

PostGIS : `ST_AsText(geom)`.

Renvoie la représentation WKT (*Well-Known Text*) de la géométrie, dans la forme compacte de PostGIS : aucune espace
après les virgules, `MULTIPOINT((x y),(x y))`, le type suivi de `EMPTY` pour une géométrie vide (`POINT EMPTY`,
`POLYGON EMPTY`, …) et `GEOMETRYCOLLECTION(...)` pour une collection (non imbriquée). Chaque nombre s'écrit avec la
plus courte représentation décimale qui redonne le même `float64` à la relecture. La fonction ignore une éventuelle
troisième coordonnée, là où PostGIS écrit `POINT Z (…)`.

Différence avec PostGIS : PostGIS écrit au plus 15 chiffres significatifs ; les deux textes sont identiques pour des
coordonnées à 7 décimales. Relu par un autre analyseur WKT, le texte produit par l'extension restitue exactement les
géométries d'origine.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_astext({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]})"
```
```mdtest-output
"POLYGON((-71.3 46.8,-71.2 46.8,-71.2 46.9,-71.3 46.9,-71.3 46.8),(-71.27 46.83,-71.27 46.87,-71.23 46.87,-71.23 46.83,-71.27 46.83))"
```

### Usages courants {#common-uses}

**Afficher une géométrie dans un rapport**, en WKT, un format lisible et concis pour un point :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'Point' | values {name, wkt:st_astext(g)}"
```
```mdtest-output
{name:"Québec/Jean-Lesage station",wkt:"POINT(-71.38 46.79)"}
```

## st_asgeojson {#st_asgeojson}

```
st_asgeojson(g geometry) -> string
```

PostGIS : `ST_AsGeoJSON(geom)`.

Renvoie la représentation GeoJSON de la géométrie, sans espaces, avec des nombres arrondis à 9 décimales au plus (la
valeur par défaut de PostGIS). La fonction ignore une éventuelle troisième coordonnée, que PostGIS conserve. Une
GeometryCollection s'écrit `{"type":"GeometryCollection","geometries":[…]}`.

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_asgeojson(st_point(-71.123456789123, 46.8))"
```
```mdtest-output
"{\"type\":\"Point\",\"coordinates\":[-71.123456789,46.8]}"
```

### Usages courants {#common-uses-1}

*Performances à grande échelle : [GeoJSON et GeoJSONSeq](../../benchmarks.md#geojson-and-geojsonseq-reading-and-writing) dans les Bancs d'essai.*

**Écrire une couche pour une carte Web** : la géométrie de chaque ligne devient une chaîne GeoJSON, à placer dans une
Feature avec ses propriétés :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'Point' | values {name, geometry:st_asgeojson(g)}"
```
```mdtest-output
{name:"Québec/Jean-Lesage station",geometry:"{\"type\":\"Point\",\"coordinates\":[-71.38,46.79]}"}
```

## st_asgeojson_digits {#st_asgeojson_digits}

```
st_asgeojson_digits(g geometry, digits int) -> string
```

PostGIS : `ST_AsGeoJSON(geom, maxdecimaldigits)`.

Comme `st_asgeojson`, avec au plus `digits` décimales.

Différence avec PostGIS : la fonction porte un nom distinct, car les fonctions SuperSQL ont un nombre d'arguments fixe
(pas de paramètre facultatif).

Exemple :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_asgeojson_digits(st_point(-71.123456789123, 46.8), 3)"
```
```mdtest-output
"{\"type\":\"Point\",\"coordinates\":[-71.123,46.8]}"
```

### Usages courants {#common-uses-2}

**Réduire la taille des fichiers destinés au Web** : 5 décimales (environ 1 m) suffisent pour une carte des
rivières. L'exemple compare une ligne telle que numérisée, avec tous ses chiffres, puis avec 5 décimales :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {type:'LineString', coordinates:[[-71.3712345678, 46.8601234567], [-71.3298765432, 46.8412345678], [-71.2901234567, 46.8298765432]]} | values {full:st_asgeojson(this), digits_5:st_asgeojson_digits(this, 5)}"
```
```mdtest-output
{full:"{\"type\":\"LineString\",\"coordinates\":[[-71.371234568,46.860123457],[-71.329876543,46.841234568],[-71.290123457,46.829876543]]}",digits_5:"{\"type\":\"LineString\",\"coordinates\":[[-71.37123,46.86012],[-71.32988,46.84123],[-71.29012,46.82988]]}"}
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
  SELECT id, st_astext(g) AS wkt FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,wkt:"POLYGON((-71.3 46.8,-71.2 46.8,-71.2 46.9,-71.3 46.9,-71.3 46.8))"}
{id:2,wkt:"LINESTRING(-71.3 46.8,-71.25 46.85,-71.2 46.8)"}
{id:3,wkt:"POINT(-71.25 46.85)"}
```

Chaque coordonnée est restituée telle qu'elle est écrite dans le fichier, puisque cette écriture est la plus courte
représentation décimale de son `float64`. Le texte ne comporte que deux dimensions : `st_astext`, comme
`st_asgeojson`, ignore sans avertissement une troisième coordonnée (`POINT(-71.2 46.8)` pour `[-71.2,46.8,120.5]`).

## Voir aussi {#see-also}

- PostGIS : [Geometry Output](https://postgis.net/docs/reference.html#Geometry_Outputs)
