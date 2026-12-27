# WKB, polylignes, tuiles vectorielles {#wkb-polylines-vector-tiles}

*Fonctions*

WKB et EWKB, polylignes encodées, géométries des tuiles vectorielles

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-formats.spq`.  Les exemples
s'exécutent dans le répertoire `lib/`.  Pour WKT, EWKT, GeoJSON, KML, GML, SVG et geohash, voir les formats texte
([WKT, SVG, KML, GML, Geohash](st_formats.md)) et la [Sortie en texte](st_output.md) ; pour des tuiles entières et des
fichiers FlatGeobuf, les [opérateurs](../operators/geo_formats.md).

SuperSQL n'a pas d'opérations sur les bits : les octets passent par `hex()`, les entiers par la division et le reste, et un
`float64` est décomposé en signe, exposant et mantisse par l'arithmétique (multiplier par une puissance de deux est exact) ;
l'aller-retour est donc exact au bit près, nombres sous-normaux compris.

| Fonction | Renvoie |
|---|---|
| [`st_asbinary`](#st_asbinary-st_asewkb-st_ashexewkb) | bytes |
| [`st_asewkb`](#st_asbinary-st_asewkb-st_ashexewkb) | bytes |
| [`st_ashexewkb`](#st_asbinary-st_asewkb-st_ashexewkb) | string |
| [`st_geomfromwkb`, `st_geomfromewkb`](#st_geomfromwkb-st_geomfromewkb) | geometry |
| [`st_asencodedpolyline`](#st_asencodedpolyline-st_linefromencodedpolyline) | string |
| [`st_linefromencodedpolyline`](#st_asencodedpolyline-st_linefromencodedpolyline) | LineString |
| [`st_tileenvelope`](#st_tileenvelope) | boîte |
| [`st_asmvtgeom`](#st_asmvtgeom) | géométrie en coordonnées de tuile |

## st_asbinary, st_asewkb, st_ashexewkb {#st_asbinary-st_asewkb-st_ashexewkb}

```
st_asbinary(g geometry) -> bytes
st_asewkb(g geometry) -> bytes
st_ashexewkb(g geometry) -> string
```

PostGIS : `ST_AsBinary(geom)`, `ST_AsEWKB(geom)`, `ST_AsHEXEWKB(geom)`.

WKB ISO en ordre d'octets petit-boutiste (NDR) : types 1 à 7, et 1001 à 1007 quand les positions portent une altitude.
L'EWKB ajoute le SRID 4326 (indicateur `0x20000000`, et `0x80000000` pour une altitude), comme le fait PostGIS pour une
géométrie en EPSG:4326 ; `st_ashexewkb` l'écrit en chiffres hexadécimaux majuscules.  Un point vide s'écrit avec des
coordonnées NaN, et une coordonnée NaN ou infinie, -0,0 et les nombres sous-normaux comme les écrit IEEE 754, comme le fait
PostGIS.  Comparé à `AsBinary` de SpatiaLite sur 120 géométries des six types : les mêmes octets.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-formats.spq -s -c "values st_asbinary(st_point(-71.2, 46.8)), st_ashexewkb(st_point(-71.2, 46.8))"
```
```mdtest-output
0x0101000000cdcccccccccc51c06666666666664740
"0101000020E6100000CDCCCCCCCCCC51C06666666666664740"
```

## st_geomfromwkb, st_geomfromewkb {#st_geomfromwkb-st_geomfromewkb}

```
st_geomfromwkb(wkb bytes | string) -> geometry
st_geomfromewkb(ewkb bytes | string) -> geometry
```

PostGIS : `ST_GeomFromWKB(bytea)`, `ST_GeomFromEWKB(bytea)`.

Des octets, ou une chaîne de chiffres hexadécimaux.  L'un ou l'autre ordre d'octets ; les types ISO (les 1000 : Z, les
2000 : M, les 3000 : ZM) et les indicateurs EWKB (Z, M, SRID : le SRID est lu puis écarté) ; une GeometryCollection de
géométries simples.  Les valeurs supplémentaires (Z, M) restent dans les positions.  Un anneau qui n'est pas fermé, ou
qui a moins de quatre positions, est une erreur qui nomme la fonction
(`st_geomfromwkb: every ring must be closed and have 4 positions or more`), comme dans PostGIS.

**Méthode.**  La place d'un anneau dans les octets dépend de la taille des anneaux qui le précèdent : c'est un parcours.
SuperSQL n'a pas de boucle ; chaque pas du parcours lit donc le nombre de positions d'un anneau ou l'en-tête d'une partie,
par blocs de 16 pas sautés une fois le parcours terminé, jusqu'à 1024 parties et anneaux ; puis toutes les positions sont
décodées d'un coup.  Chaque bloc s'ajoute au plan de la requête, pas à chaque ligne : une requête qui lit du WKB coûte
environ 0,4 s de plus, quel que soit son nombre de lignes.  Comparé à SpatiaLite sur les mêmes 120 géométries : les mêmes
géométries.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-formats.spq -s -c "values st_astext(st_geomfromwkb(0x0101000000cdcccccccccc51c06666666666664740)), st_astext(st_geomfromewkb('0101000020E6100000CDCCCCCCCCCC51C06666666666664740')), st_astext(st_geomfromwkb('00000000013ff00000000000004000000000000000'))"
```
```mdtest-output
"POINT(-71.2 46.8)"
"POINT(-71.2 46.8)"
"POINT(1 2)"
```

## st_asencodedpolyline, st_linefromencodedpolyline {#st_asencodedpolyline-st_linefromencodedpolyline}

```
st_asencodedpolyline(line LineString) -> string
st_asencodedpolyline_p(line LineString, precision int64) -> string
st_linefromencodedpolyline(text string) -> LineString
st_linefromencodedpolyline_p(text string, precision int64) -> LineString
```

PostGIS : `ST_AsEncodedPolyline(geom, nprecision = 5)`, `ST_LineFromEncodedPolyline(polyline, precision = 5)`.

La polyligne encodée de Google : la latitude, puis la longitude, arrondies à 10^-precision (5 par défaut), chacune écrite
comme l'écart avec la position précédente, par blocs de 5 bits rendus en caractères imprimables.  Comparé à une
implémentation de référence sur 200 lignes aléatoires, aux précisions 5 et 6 : le même texte, et les mêmes positions
relues.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-formats.spq -s -c "values st_asencodedpolyline(st_geomfromtext('LINESTRING(-120.2 38.5,-120.95 40.7,-126.453 43.252)')), st_astext(st_linefromencodedpolyline('_p~iF~ps|U_ulLnnqC_mqNvxq\`@'))"
```
```mdtest-output
"_p~iF~ps|U_ulLnnqC_mqNvxq`@"
"LINESTRING(-120.2 38.5,-120.95 40.7,-126.453 43.252)"
```

## st_tileenvelope {#st_tileenvelope}

```
st_tileenvelope(z int64, x int64, y int64) -> {xmin, ymin, xmax, ymax}
```

PostGIS : `ST_TileEnvelope(z, x, y)`.

La boîte de la tuile `z/x/y` du schéma Web habituel (y vers le bas à partir du nord), en mètres Web Mercator
(EPSG:3857).

## st_asmvtgeom {#st_asmvtgeom}

```
st_asmvtgeom(g geometry, box {xmin, ymin, xmax, ymax}, extent int64, buffer int64) -> geometry | null
```

PostGIS : `ST_AsMVTGeom(ST_Transform(geom, 3857), box, extent, buffer, true)`.

`g` (longitude, latitude) dans les coordonnées entières de la tuile : projetée en Web Mercator, découpée selon la boîte
élargie de `buffer` unités de tuile, y vers le bas, positions arrondies, positions répétées écartées, morceaux qui
disparaissent écartés, anneaux extérieurs de superficie positive en coordonnées de tuile (le sens d'enroulement de la
spécification) et trous de superficie négative.  `null` quand il ne reste rien.  Les lignes vont ensuite à
[geo_asmvt](../operators/geo_formats.md#geo_asmvt).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-formats.spq -s -c "values st_asmvtgeom(st_point(-71.2, 46.8), st_tileenvelope(10, 309, 361), 4096, 256), st_asmvtgeom(st_geomfromtext('LINESTRING(-71.3 46.75,-71.1 46.85)'), st_tileenvelope(10, 309, 361), 4096, 64)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[1948.,1.]}::Point
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[783.,852.],[2036.,-64.]]}::LineString
```

Comparé à l'écriture MVT de GDAL sur 240 entités (points, lignes, polygones) dans la tuile `8/77/90` : les mêmes points,
les mêmes superficies de polygones en unités de tuile, et les mêmes lignes (GDAL ajoute des positions intermédiaires,
toutes à moins de 0,65 unité de tuile de celles-ci).

## Voir aussi {#see-also}

- [WKT, SVG, KML, GML, Geohash](st_formats.md) : l'entrée en WKT et en EWKT
- PostGIS [ST_AsBinary](https://postgis.net/docs/ST_AsBinary.html), [ST_GeomFromWKB](https://postgis.net/docs/ST_GeomFromWKB.html),
  [ST_AsEncodedPolyline](https://postgis.net/docs/ST_AsEncodedPolyline.html), [ST_AsMVTGeom](https://postgis.net/docs/ST_AsMVTGeom.html)
