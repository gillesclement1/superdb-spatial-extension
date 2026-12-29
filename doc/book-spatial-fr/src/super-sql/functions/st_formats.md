# st_* WKT, SVG, KML, GML, geohash {#st_-wkt-svg-kml-gml-geohash}

*Fonctions*

Entrée et sortie en texte, geohash

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (incluez les cinq). Les exemples
s'exécutent dans le dossier `lib/`.

Chaque nombre s'écrit en notation fixe, avec le plus court nombre décimal qui restitue le même float64 à la relecture,
et au plus 15 décimales (comme PostGIS 3.1 et ses versions suivantes). Lorsque PostGIS accepte une option sous forme
d'argument supplémentaire, la fonction correspondante porte un second nom (`spatial.assvg_opts`, `spatial.askml_digits`,
`spatial.asgml_digits`, `spatial.geohash_n`, `spatial.pointfromgeohash_n`), car SuperSQL ne permet pas de surcharger une fonction.

| Fonction | Renvoie |
|---|---|
| [`spatial.geomfromtext`](#spatialgeomfromtext) | geometry |
| [`spatial.asewkt`](#spatialasewkt) | string |
| [`spatial.assvg`](#spatialassvg) | string |
| [`spatial.askml`](#spatialaskml) | string |
| [`spatial.asgml`](#spatialasgml) | string |
| [`spatial.geohash`](#spatialgeohash) | string |
| [`spatial.pointfromgeohash`](#spatialpointfromgeohash) | Point |

## spatial.geomfromtext {#spatialgeomfromtext}

```
spatial.geomfromtext(wkt string) -> geometry
spatial.geomfromewkt(ewkt string) -> geometry
```

PostGIS : `ST_GeomFromText(text)`, `ST_GeomFromEWKT(text)`.

Lit le WKT d'un Point, d'une LineString, d'un Polygon, des types Multi ou d'une GeometryCollection (non imbriquée),
ainsi que `EMPTY`, Z, M et ZM (les valeurs supplémentaires restent dans les positions), en majuscules comme en
minuscules. Un préfixe EWKT `SRID=n;` autre que 4326, 4269 ou 4617 déclenche la conversion des positions en longitude
et en latitude par [`spatial.transform`](st_transform.md). Un SRID que cette fonction ne connaît pas produit une erreur
(voir [Projections prises en charge](st_transform.md#supported-projections) ; d'autres projections sont envisagées et
seront ajoutées progressivement).

Performance : la fonction analyse toute la chaîne avec des expressions régulières, puis la lit comme une valeur SUP,
ce qui consomme beaucoup de mémoire. Pour de grandes couches, chargez plutôt du GeoJSON ou du GeoParquet
([spatial.from_geoarrow](geo_from_geoarrow.md)) que du WKT.

Comme dans PostGIS, un anneau non fermé ou de moins de quatre positions produit une erreur :

```mdtest-command dir=lib
super -s -c "import spatial values spatial.geomfromtext('POLYGON((-71.3 46.8,-71.2 46.8,-71.2 46.9))')"
```
```mdtest-output
error({message:"spatial.geomfromtext: every ring must be closed and have 4 positions or more",on:"POLYGON((-71.3 46.8,-71.2 46.8,-71.2 46.9))"})
```

```mdtest-command dir=lib
super -s -c "import spatial values spatial.geomfromtext('MULTIPOINT((-71.2 46.8),(-71.3 46.9))'), spatial.geomfromtext('GEOMETRYCOLLECTION(POINT(-71.2 46.8),LINESTRING(-71.2 46.8,-71.3 46.9))')"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.MultiPoint"={coordinates:["spatial.Position"],bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[[-71.2,46.8],[-71.3,46.9]]}::spatial.MultiPoint
type "spatial.LineString"={coordinates:["spatial.Position"],bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.MultiLineString"={coordinates:[["spatial.Position"]],bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.MultiPolygon"={coordinates:[[["spatial.Position"]]],bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.Polygon"={coordinates:[["spatial.Position"]],bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.Geometry"="spatial.GeometryCollection"|"spatial.LineString"|"spatial.MultiLineString"|"spatial.MultiPoint"|"spatial.MultiPolygon"|"spatial.Point"|"spatial.Polygon"
type "spatial.GeometryCollection"={geometries:["spatial.Geometry"],bbox?:"spatial.BBox",foreign?:super(all)}
{geometries:[{coordinates:[-71.2,46.8]}::spatial.Point,{coordinates:[[-71.2,46.8],[-71.3,46.9]]}::spatial.LineString]::[Geometry]}::spatial.GeometryCollection
```

```mdtest-command dir=lib
super -s -c "import spatial values spatial.geomfromtext('SRID=32198;POINT(-205749.442 315495.610)')"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-71.19999999471099,46.80000000167801]}::spatial.Point
```

## spatial.asewkt {#spatialasewkt}

```
spatial.asewkt(g geometry) -> string
```

PostGIS : `ST_AsEWKT(geom)`.

Écrit `SRID=4326;` suivi du WKT, dans la forme étendue de PostGIS (`MULTIPOINT(1 2,3 4)`). La fonction accepte aussi
les GeometryCollection.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.asewkt(spatial.collect_geom(spatial.point(-71.2, 46.8), spatial.point(-71.3, 46.9)))"
```
```mdtest-output
"SRID=4326;MULTIPOINT(-71.2 46.8,-71.3 46.9)"
```

## spatial.assvg {#spatialassvg}

```
spatial.assvg(g geometry) -> string
spatial.assvg_opts(g geometry, rel int64, maxdecimals int64) -> string
```

PostGIS : `ST_AsSVG(geom, rel, maxdecimaldigits)`.

Produit les données de tracé SVG, avec y de signe inversé (l'axe y du SVG est orienté vers le bas). Un point s'écrit
`cx="x" cy="-y"` (en relatif : `x="x" y="-y"`), une ligne `M x -y L x -y …` (en relatif : `M x -y l dx -dy …`) et un
anneau `M … Z`, sans sa position de fermeture.

Performance : la forme absolue a un coût comparable à celui de `spatial.asewkt`. La forme relative (`spatial.assvg_opts(g, 1, n)`)
indexe chaque position pour calculer les écarts, ce qui la rend plus lente et plus consommatrice de mémoire. Réservez-la
à quelques géométries ; pour des couches entières, préférez la forme absolue.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.assvg({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}), spatial.assvg_opts({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 1, 2)"
```
```mdtest-output
"M -71.3 -46.8 L -71.2 -46.8 -71.2 -46.9 -71.3 -46.9 Z"
"M -71.3 -46.8 l 0.05 -0.05 0.05 0.05"
```

## spatial.askml {#spatialaskml}

```
spatial.askml(g geometry) -> string
spatial.askml_digits(g geometry, maxdecimals int64) -> string
```

PostGIS : `ST_AsKML(geom, maxdecimaldigits)`.

Produit une géométrie KML 2.2. Les types Multi et les collections deviennent des `MultiGeometry`.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.askml(spatial.point(-71.2, 46.8)), spatial.askml_digits({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 2)"
```
```mdtest-output
"<"spatial.Point"><coordinates>-71.2,46.8</coordinates></Point>"
"<"spatial.LineString"><coordinates>-71.3,46.8 -71.25,46.85 -71.2,46.8</coordinates></LineString>"
```

## spatial.asgml {#spatialasgml}

```
spatial.asgml(g geometry) -> string
spatial.asgml_digits(g geometry, maxdecimals int64) -> string
```

PostGIS : `ST_AsGML(geom)` (GML 2, srsName court).

Produit du GML 2, avec `srsName="EPSG:4326"` sur l'élément extérieur.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.asgml(spatial.collect_geom(spatial.point(-71.2, 46.8), spatial.point(-71.3, 46.9)))"
```
```mdtest-output
"<gml:MultiPoint srsName=\"EPSG:4326\"><gml:pointMember><gml:Point><gml:coordinates>-71.2,46.8</gml:coordinates></gml:Point></gml:pointMember><gml:pointMember><gml:Point><gml:coordinates>-71.3,46.9</gml:coordinates></gml:Point></gml:pointMember></gml:MultiPoint>"
```

## spatial.geohash {#spatialgeohash}

```
spatial.geohash(g geometry) -> string
spatial.geohash_n(g geometry, maxchars int64) -> string
```

PostGIS : `ST_GeoHash(geom, maxchars)`.

Calcule le geohash d'un point (20 caractères par défaut) ou, pour une autre géométrie, celui du centre de son rectangle
englobant. Suivant la règle de PostGIS, le geohash compte alors autant de caractères qu'il en faut pour que le rectangle
englobant tienne dans une seule cellule. Comme SuperSQL ne dispose pas d'opérateur bit à bit, la fonction reprend la
bissection de PostGIS en arithmétique entière.

Performance : faute d'opérateurs bit à bit, chaque caractère exige dix divisions entières.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.geohash(spatial.point(-126, 48)), spatial.geohash_n(spatial.point(-71.2, 46.8), 7), spatial.geohash({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
"c0w3hf1s70w3hf1s70w3"
"f2m65z9"
"f2m6"
```

## spatial.pointfromgeohash {#spatialpointfromgeohash}

```
spatial.pointfromgeohash(h string) -> Point
spatial.pointfromgeohash_n(h string, precision int64) -> Point
```

PostGIS : `ST_PointFromGeoHash(geohash, precision)`.

Renvoie le centre de la cellule que désigne le geohash (ou ses `precision` premiers caractères). Un geohash désigne une
cellule, et non un point : le point renvoyé diffère donc de la position encodée, dont il peut s'éloigner d'une
demi-cellule. La cellule se réduit à chaque caractère supplémentaire. Dans le sud du Québec, elle mesure environ 150 m
du nord au sud sur 100 m d'est en ouest avec 7 caractères, et environ 156 km sur 107 km avec 3 (les deux points de
l'exemple ci-dessous).

Performance : comme `spatial.geohash`, la fonction sépare les bits par arithmétique entière.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.pointfromgeohash('f2m673k'), spatial.pointfromgeohash_n('f2m673k', 3)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-71.21818542480469,46.80931091308594]}::spatial.Point
{coordinates:[-71.015625,47.109375]}::spatial.Point
```
