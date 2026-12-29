# WKB, polylignes, tuiles vectorielles {#wkb-polylines-vector-tiles}

*Fonctions*

WKB et EWKB, polylignes encodées, géométries des tuiles vectorielles

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-formats.spq`. Les exemples
s'exécutent dans le dossier `lib/`. Pour WKT, EWKT, GeoJSON, KML, GML, SVG et geohash, voir les formats texte
([WKT, SVG, KML, GML, Geohash](st_formats.md)) et la [Sortie en texte](st_output.md) ; pour des tuiles entières et
des fichiers FlatGeobuf, voir les [opérateurs](../operators/geo_formats.md).

SuperSQL n'offre pas d'opérations sur les bits. Les octets sont donc traités au moyen de `hex()`, les entiers au moyen
de la division et du reste, et l'arithmétique décompose un `float64` en signe, exposant et mantisse (une multiplication
par une puissance de deux est exacte). La conversion aller-retour reste ainsi exacte au bit près, nombres sous-normaux
compris.

| Fonction | Renvoie |
|---|---|
| [`spatial.asbinary`](#spatialasbinary-spatialasewkb-spatialashexewkb) | bytes |
| [`spatial.asewkb`](#spatialasbinary-spatialasewkb-spatialashexewkb) | bytes |
| [`spatial.ashexewkb`](#spatialasbinary-spatialasewkb-spatialashexewkb) | string |
| [`spatial.geomfromwkb`, `spatial.geomfromewkb`](#spatialgeomfromwkb-spatialgeomfromewkb) | geometry |
| [`spatial.asencodedpolyline`](#spatialasencodedpolyline-spatiallinefromencodedpolyline) | string |
| [`spatial.linefromencodedpolyline`](#spatialasencodedpolyline-spatiallinefromencodedpolyline) | LineString |
| [`spatial.tileenvelope`](#spatialtileenvelope) | rectangle englobant (enregistrement) |
| [`spatial.asmvtgeom`](#spatialasmvtgeom) | géométrie en coordonnées de tuile |

## spatial.asbinary, spatial.asewkb, spatial.ashexewkb {#spatialasbinary-spatialasewkb-spatialashexewkb}

```
spatial.asbinary(g geometry) -> bytes
spatial.asewkb(g geometry) -> bytes
spatial.ashexewkb(g geometry) -> string
```

PostGIS : `ST_AsBinary(geom)`, `ST_AsEWKB(geom)`, `ST_AsHEXEWKB(geom)`.

Ces fonctions écrivent du WKB ISO en ordre d'octets petit-boutiste (NDR) : types 1 à 7, et 1001 à 1007 quand les
positions portent une altitude. L'EWKB ajoute le SRID 4326 (indicateur `0x20000000`, plus `0x80000000` pour une
altitude), comme PostGIS pour une géométrie en EPSG:4326 ; `spatial.ashexewkb` l'écrit en chiffres hexadécimaux
majuscules. Un point vide s'écrit avec des coordonnées NaN. Une coordonnée NaN ou infinie, -0,0 et les nombres
sous-normaux s'écrivent selon IEEE 754, comme dans PostGIS. Comparées à `AsBinary` de SpatiaLite sur 120 géométries
des six types, elles produisent les mêmes octets.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.asbinary(spatial.point(-71.2, 46.8)), spatial.ashexewkb(spatial.point(-71.2, 46.8))"
```
```mdtest-output
0x0101000000cdcccccccccc51c06666666666664740
"0101000020E6100000CDCCCCCCCCCC51C06666666666664740"
```

## spatial.geomfromwkb, spatial.geomfromewkb {#spatialgeomfromwkb-spatialgeomfromewkb}

```
spatial.geomfromwkb(wkb bytes | string) -> geometry
spatial.geomfromewkb(ewkb bytes | string) -> geometry
```

PostGIS : `ST_GeomFromWKB(bytea)`, `ST_GeomFromEWKB(bytea)`.

Ces fonctions lisent des octets, ou une chaîne de chiffres hexadécimaux. Elles acceptent les deux ordres d'octets,
les types ISO (série 1000 : Z, série 2000 : M, série 3000 : ZM), les indicateurs EWKB (Z, M, SRID : le SRID est lu
puis écarté) et une GeometryCollection de géométries simples. Les valeurs supplémentaires (Z, M) restent dans les
positions. Comme dans PostGIS, un anneau non fermé, ou qui compte moins de quatre positions, produit une erreur qui
nomme la fonction (`spatial.geomfromwkb: every ring must be closed and have 4 positions or more`).

**Méthode.** La position d'un anneau dans la séquence d'octets dépend de la taille des anneaux qui le précèdent : les
octets doivent donc être parcourus séquentiellement. Comme SuperSQL ne dispose pas de boucle, chaque étape du
parcours lit le nombre de positions d'un anneau ou l'en-tête d'une partie. Les étapes sont regroupées en blocs de 16,
ignorés une fois le parcours terminé, jusqu'à 1024 parties et anneaux ; toutes les positions sont ensuite décodées en
une seule passe. Chaque bloc alourdit le plan de la requête, et non le traitement de chaque ligne : une requête qui
lit du WKB coûte environ 0,4 s de plus, quel que soit son nombre de lignes. Comparées à
SpatiaLite sur les mêmes 120 géométries, les fonctions relisent les mêmes géométries.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.astext(spatial.geomfromwkb(0x0101000000cdcccccccccc51c06666666666664740)), spatial.astext(spatial.geomfromewkb('0101000020E6100000CDCCCCCCCCCC51C06666666666664740')), spatial.astext(spatial.geomfromwkb('00000000013ff00000000000004000000000000000'))"
```
```mdtest-output
"POINT(-71.2 46.8)"
"POINT(-71.2 46.8)"
"POINT(1 2)"
```

## spatial.asencodedpolyline, spatial.linefromencodedpolyline {#spatialasencodedpolyline-spatiallinefromencodedpolyline}

```
spatial.asencodedpolyline(line LineString) -> string
spatial.asencodedpolyline_p(line LineString, precision int64) -> string
spatial.linefromencodedpolyline(text string) -> LineString
spatial.linefromencodedpolyline_p(text string, precision int64) -> LineString
```

PostGIS : `ST_AsEncodedPolyline(geom, nprecision = 5)`, `ST_LineFromEncodedPolyline(polyline, precision = 5)`.

Ces fonctions écrivent et lisent la polyligne encodée de Google : la latitude, puis la longitude, arrondies à
10^-precision (5 par défaut). Chaque valeur s'écrit comme l'écart avec la position précédente, par blocs de 5 bits
convertis en caractères imprimables. Comparées à une implémentation de référence sur 200 lignes aléatoires, aux
précisions 5 et 6, elles produisent le même texte et relisent les mêmes positions.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.asencodedpolyline(spatial.geomfromtext('LINESTRING(-120.2 38.5,-120.95 40.7,-126.453 43.252)')), spatial.astext(spatial.linefromencodedpolyline('_p~iF~ps|U_ulLnnqC_mqNvxq\`@'))"
```
```mdtest-output
"_p~iF~ps|U_ulLnnqC_mqNvxq`@"
"LINESTRING(-120.2 38.5,-120.95 40.7,-126.453 43.252)"
```

## spatial.tileenvelope {#spatialtileenvelope}

```
spatial.tileenvelope(z int64, x int64, y int64) -> {xmin, ymin, xmax, ymax}
```

PostGIS : `ST_TileEnvelope(z, x, y)`.

Le rectangle englobant de la tuile `z/x/y` dans le schéma Web habituel (y croissant vers le bas à partir du nord), en
mètres Web Mercator (EPSG:3857).

## spatial.asmvtgeom {#spatialasmvtgeom}

```
spatial.asmvtgeom(g geometry, box {xmin, ymin, xmax, ymax}, extent int64, buffer int64) -> geometry | null
```

PostGIS : `ST_AsMVTGeom(ST_Transform(geom, 3857), box, extent, buffer, true)`.

Convertit `g` (en longitude et latitude) dans les coordonnées entières de la tuile. La fonction projette la géométrie en
Web Mercator, la découpe selon le rectangle de la tuile élargi de `buffer` unités de tuile et oriente y vers le bas.
Elle arrondit les positions, écarte les positions répétées et les morceaux qui disparaissent, puis oriente les anneaux
extérieurs avec une superficie positive en coordonnées de tuile (le sens de parcours de la spécification) et les trous
avec une superficie négative. Elle renvoie `null` quand il ne reste rien. Les lignes ainsi produites sont ensuite
transmises à [spatial.asmvt](../operators/geo_formats.md#spatialasmvt).

```mdtest-command dir=lib
super -s -c "import spatial values spatial.asmvtgeom(spatial.point(-71.2, 46.8), spatial.tileenvelope(10, 309, 361), 4096, 256), spatial.asmvtgeom(spatial.geomfromtext('LINESTRING(-71.3 46.75,-71.1 46.85)'), spatial.tileenvelope(10, 309, 361), 4096, 64)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[1948.,1.]}::spatial.Point
type "spatial.LineString"={coordinates:["spatial.Position"],bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[[783.,852.],[2036.,-64.]]}::spatial.LineString
```

Comparée à l'écriture MVT de GDAL sur 240 entités géographiques (points, lignes, polygones) dans la tuile `8/77/90`,
la fonction produit les mêmes points, les mêmes superficies de polygones en unités de tuile et les mêmes lignes. GDAL
ajoute seulement des positions intermédiaires, toutes à moins de 0,65 unité de tuile de celles de la fonction.

## Voir aussi {#see-also}

- [WKT, SVG, KML, GML, Geohash](st_formats.md) : l'entrée en WKT et en EWKT
- Dans la documentation de PostGIS : [ST_AsBinary](https://postgis.net/docs/ST_AsBinary.html), [ST_GeomFromWKB](https://postgis.net/docs/ST_GeomFromWKB.html),
  [ST_AsEncodedPolyline](https://postgis.net/docs/ST_AsEncodedPolyline.html), [ST_AsMVTGeom](https://postgis.net/docs/ST_AsMVTGeom.html)
