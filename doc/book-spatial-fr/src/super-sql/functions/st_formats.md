# st_* WKT, SVG, KML, GML, geohash {#st_-wkt-svg-kml-gml-geohash}

*Fonctions*

entrée et sortie en texte, geohash

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (incluez les cinq).  Les exemples
s'exécutent dans le répertoire `lib/`.

Les nombres s'écrivent sous la forme du plus court décimal qui se relit en le même float64, en notation fixe, avec au plus
15 décimales (PostGIS 3.1 et versions suivantes).  Les fonctions dotées d'une option que PostGIS passe en argument
supplémentaire ont un second nom (`st_assvg_opts`, `st_askml_digits`, `st_asgml_digits`, `st_geohash_n`,
`st_pointfromgeohash_n`) : les fonctions SuperSQL ne peuvent pas être surchargées.

| Fonction | Renvoie |
|---|---|
| [`st_geomfromtext`](#st_geomfromtext) | geometry |
| [`st_asewkt`](#st_asewkt) | string |
| [`st_assvg`](#st_assvg) | string |
| [`st_askml`](#st_askml) | string |
| [`st_asgml`](#st_asgml) | string |
| [`st_geohash`](#st_geohash) | string |
| [`st_pointfromgeohash`](#st_pointfromgeohash) | Point |

## st_geomfromtext {#st_geomfromtext}

```
st_geomfromtext(wkt string) -> geometry
st_geomfromewkt(ewkt string) -> geometry
```

PostGIS : `ST_GeomFromText(text)`, `ST_GeomFromEWKT(text)`.

Point, LineString, Polygon, les types Multi, une GeometryCollection (non imbriquée), `EMPTY`, Z, M et ZM (les valeurs supplémentaires restent dans les positions), en majuscules comme en minuscules.  Un préfixe EWKT `SRID=n;` autre que 4326, 4269 ou 4617 convertit les positions en longitude et latitude avec [`st_transform`](st_transform.md) (un SRID qu'elle ne connaît pas est une erreur ; voir [Projections prises en charge](st_transform.md#supported-projections), auxquelles d'autres s'ajouteront peu à peu).

Performance : le texte est analysé avec des expressions régulières sur toute la chaîne, puis lu comme une valeur SUP, ce
qui demande beaucoup de mémoire sur de grandes couches.  Pour de grandes couches, chargez du GeoJSON ou du
GeoParquet ([geo_from_geoarrow](geo_from_geoarrow.md)) plutôt que du WKT.

Un anneau qui n'est pas fermé, ou qui a moins de quatre positions, est une erreur, comme dans PostGIS :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_geomfromtext('POLYGON((-71.3 46.8,-71.2 46.8,-71.2 46.9))')"
```
```mdtest-output
error({message:"st_geomfromtext: every ring must be closed and have 4 positions or more",on:"POLYGON((-71.3 46.8,-71.2 46.8,-71.2 46.9))"})
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_geomfromtext('MULTIPOINT((-71.2 46.8),(-71.3 46.9))'), st_geomfromtext('GEOMETRYCOLLECTION(POINT(-71.2 46.8),LINESTRING(-71.2 46.8,-71.3 46.9))')"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type MultiPoint={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[-71.2,46.8],[-71.3,46.9]]}::MultiPoint
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
type MultiLineString={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
type MultiPolygon={coordinates:[[[Position]]],bbox?:BBox,foreign?:super(all)}
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
type Geometry=GeometryCollection|LineString|MultiLineString|MultiPoint|MultiPolygon|Point|Polygon
type GeometryCollection={geometries:[Geometry],bbox?:BBox,foreign?:super(all)}
{geometries:[{coordinates:[-71.2,46.8]}::Point,{coordinates:[[-71.2,46.8],[-71.3,46.9]]}::LineString]::[Geometry]}::GeometryCollection
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_geomfromtext('SRID=32198;POINT(-205749.442 315495.610)')"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.19999999471099,46.80000000167801]}::Point
```

## st_asewkt {#st_asewkt}

```
st_asewkt(g geometry) -> string
```

PostGIS : `ST_AsEWKT(geom)`.

`SRID=4326;` puis le WKT, dans la forme étendue de PostGIS (`MULTIPOINT(1 2,3 4)`) ; GeometryCollection comprise.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_asewkt(st_collect(st_point(-71.2, 46.8), st_point(-71.3, 46.9)))"
```
```mdtest-output
"SRID=4326;MULTIPOINT(-71.2 46.8,-71.3 46.9)"
```

## st_assvg {#st_assvg}

```
st_assvg(g geometry) -> string
st_assvg_opts(g geometry, rel int64, maxdecimals int64) -> string
```

PostGIS : `ST_AsSVG(geom, rel, maxdecimaldigits)`.

Les données de tracé SVG, y changé de signe.  Un point s'écrit `cx="x" cy="-y"` (en relatif : `x="x" y="-y"`) ; une ligne `M x -y L x -y …` (en relatif : `M x -y l dx -dy …`) ; un anneau `M … Z` sans sa position de fermeture.

Performance : la forme absolue coûte à peu près autant que `st_asewkt`.  La forme relative (`st_assvg_opts(g, 1, n)`)
indexe chaque position pour en calculer les écarts, ce qui est plus lent et demande plus de mémoire.  Elle convient pour quelques géométries ; préférez la forme absolue pour des couches entières.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_assvg({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}), st_assvg_opts({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 1, 2)"
```
```mdtest-output
"M -71.3 -46.8 L -71.2 -46.8 -71.2 -46.9 -71.3 -46.9 Z"
"M -71.3 -46.8 l 0.05 -0.05 0.05 0.05"
```

## st_askml {#st_askml}

```
st_askml(g geometry) -> string
st_askml_digits(g geometry, maxdecimals int64) -> string
```

PostGIS : `ST_AsKML(geom, maxdecimaldigits)`.

Une géométrie KML 2.2 ; les types Multi et les collections en `MultiGeometry`.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_askml(st_point(-71.2, 46.8)), st_askml_digits({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 2)"
```
```mdtest-output
"<Point><coordinates>-71.2,46.8</coordinates></Point>"
"<LineString><coordinates>-71.3,46.8 -71.25,46.85 -71.2,46.8</coordinates></LineString>"
```

## st_asgml {#st_asgml}

```
st_asgml(g geometry) -> string
st_asgml_digits(g geometry, maxdecimals int64) -> string
```

PostGIS : `ST_AsGML(geom)` (GML 2, srsName court).

GML 2, `srsName="EPSG:4326"` sur l'élément extérieur.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_asgml(st_collect(st_point(-71.2, 46.8), st_point(-71.3, 46.9)))"
```
```mdtest-output
"<gml:MultiPoint srsName=\"EPSG:4326\"><gml:pointMember><gml:Point><gml:coordinates>-71.2,46.8</gml:coordinates></gml:Point></gml:pointMember><gml:pointMember><gml:Point><gml:coordinates>-71.3,46.9</gml:coordinates></gml:Point></gml:pointMember></gml:MultiPoint>"
```

## st_geohash {#st_geohash}

```
st_geohash(g geometry) -> string
st_geohash_n(g geometry, maxchars int64) -> string
```

PostGIS : `ST_GeoHash(geom, maxchars)`.

Le geohash d'un point (20 caractères par défaut), ou du centre de la boîte d'une autre géométrie, avec autant de caractères que la boîte en tient dans une seule cellule (la règle de PostGIS).  Arithmétique entière et bissection de PostGIS : SuperSQL n'a pas d'opérateur bit à bit.

Performance : sans opérateurs bit à bit, chaque caractère demande dix divisions entières.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_geohash(st_point(-126, 48)), st_geohash_n(st_point(-71.2, 46.8), 7), st_geohash({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
"c0w3hf1s70w3hf1s70w3"
"f2m65z9"
"f2m6"
```

## st_pointfromgeohash {#st_pointfromgeohash}

```
st_pointfromgeohash(h string) -> Point
st_pointfromgeohash_n(h string, precision int64) -> Point
```

PostGIS : `ST_PointFromGeoHash(geohash, precision)`.

Le centre de la cellule du hash (ou de ses `precision` premiers caractères).  Un geohash nomme une cellule, pas un point :
le point renvoyé n'est pas la position qui a été encodée, et peut s'en trouver jusqu'à une demi-cellule.  La cellule
rapetisse à chaque caractère : dans le sud du Québec, environ 150 m du nord au sud sur 100 m d'est en ouest pour
7 caractères, environ 156 km sur 107 km pour 3 (les deux points de l'exemple ci-dessous).

Performance : comme pour `st_geohash`, les bits sont séparés par l'arithmétique entière.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_pointfromgeohash('f2m673k'), st_pointfromgeohash_n('f2m673k', 3)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.21818542480469,46.80931091308594]}::Point
{coordinates:[-71.015625,47.109375]}::Point
```
