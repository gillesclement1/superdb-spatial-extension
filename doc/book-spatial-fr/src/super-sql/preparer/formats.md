# Formats de fichiers {#file-formats}

Quel format de fichier employer pour faire entrer une couche dans SuperDB et l'en faire sortir, et ce que deviennent les autres formats.

En bref :
- **GeoJSONSeq est le format d'échange recommandé** : une entité GeoJSON par ligne, que SuperDB lit et écrit comme du
  JSON ordinaire.
- **`ogr2ogr` de GDAL convertit le reste** (Shapefile, GeoPackage, KML, FlatGeobuf, GML, File Geodatabase, …) vers
  GeoJSONSeq et à partir de lui.
- **WKT et WKB sont conservés**, pour l'échange avec des bases de données et d'autres outils, une géométrie à la fois.
- **KML, GML, MVT, les polylignes encodées et le geohash sont pris en charge par compatibilité, sans optimisation.**
- **Aucune fonction n'est retirée.**

## GeoJSONSeq {#geojsonseq}

GeoJSONSeq ([RFC 8142](https://www.rfc-editor.org/rfc/rfc8142)) est une suite d'entités GeoJSON
([RFC 7946](https://www.rfc-editor.org/rfc/rfc7946)), une par ligne, en longitude et latitude WGS 84 :

```
{"type":"Feature","properties":{"name":"A","n":1},"geometry":{"type":"Point","coordinates":[-71.2,46.8]}}
{"type":"Feature","properties":{"name":"B","n":2},"geometry":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.2,46.9]]}}
```

C'est le format d'échange recommandé parce que c'est déjà la forme propre de l'extension :
- **Aucun analyseur en SuperSQL.** Chaque ligne est lue par le lecteur JSON de SuperDB, et sa géométrie est une valeur
  GeoJSON que chaque fonction de l'extension accepte telle quelle (voir [Types](../types.md)). Les formats texte ci-dessous sont analysés par
  des fonctions écrites en SuperSQL, ligne par ligne.
- **Un flux.** Une entité par ligne : un fichier peut être coupé, concaténé, filtré avec les outils de traitement de lignes et lu en une
  seule passe, sans crochet fermant à attendre (contrairement à une `FeatureCollection`).
- **Le système de coordonnées est fixé.** Le RFC 7946 n'admet que la longitude et la latitude WGS 84, ce que
  l'extension attend.
- **GDAL le lit et l'écrit** : chaque format que GDAL connaît est donc à une commande `ogr2ogr` près.

Lire un fichier GeoJSONSeq, garder ses propriétés comme champs, et enregistrer la couche en BSUP :

```sh
super -i json -o layer.bsup -c "values {...properties, geometry}" layer.geojsonl
```

Avec la bibliothèque, le même chargement peut typer les géométries (voir [Requêtes sur les géométries typées](../typed-geometries.md))
et enregistrer leurs boîtes englobantes (voir [La boîte englobante enregistrée](../functions/st_bbox.md#the-stored-bounding-box)) :

```sh
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -i json -o layer.bsup \
  -c "values {...properties, geometry:st_addbbox(geo_typed(geometry))}" layer.geojsonl
```

Réécrivez une couche en GeoJSONSeq avec `-j` (JSON orienté ligne). Une géométrie typée n'a pas de membre `type` :
retransformez-la d'abord en GeoJSON avec [geo_untyped](../functions/geo_types.md) :

```sh
super -I geo-types.spq -j \
  -c "from layer.bsup | values {type:'Feature', properties:{name, n}, geometry:geo_untyped(geometry)}" > out.geojsonl
```

Écrivez-la sans séparateur d'enregistrements : le choix par défaut de GDAL (`-lco RS=NO`) donne une valeur JSON par ligne, que SuperDB
lit ; un fichier écrit avec `-lco RS=YES` commence chaque ligne par le caractère `0x1E`, qui n'est pas du JSON.

## Recettes avec ogr2ogr {#recipes-with-ogr2ogr}

`ogr2ogr` de [GDAL](https://gdal.org) convertit entre GeoJSONSeq et les autres formats. Quand il écrit du GeoJSONSeq,
il reprojette en longitude et latitude WGS 84 et écrit 7 décimales (environ 1 cm, la grille des prédicats) ; ce sont
deux comportements par défaut (`-lco COORDINATE_PRECISION=7`), vérifiés avec GDAL 3.13.

Vers GeoJSONSeq :

| À partir de | Commande |
|---|---|
| Shapefile | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.shp` |
| GeoPackage, une couche | `ogr2ogr -f GeoJSONSeq layer.geojsonl data.gpkg LAYER` |
| GeoPackage, certains champs et certaines lignes | `ogr2ogr -f GeoJSONSeq layer.geojsonl data.gpkg LAYER -select name,code -where "code > 100"` |
| KML | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.kml` |
| FlatGeobuf | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.fgb` |
| GML | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.gml` |
| File Geodatabase | `ogr2ogr -f GeoJSONSeq layer.geojsonl data.gdb LAYER` |
| GeoParquet | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.parquet` (ou le lire directement, plus bas) |
| Esri JSON (le `f=json` d'un serveur) | `ogr2ogr -f GeoJSONSeq layer.geojsonl ESRIJSON:layer.json` |

`ogrinfo data.gpkg` énumère les couches d'un fichier qui en a plusieurs. Certains formats ajoutent leurs propres champs : KML donne
`id`, `tessellate`, `extrude` et `visibility` (et son `name` devient `Name`), GML un `gml_id` ; gardez les champs
voulus avec `-select`. Une source projetée (EPSG:32198, un fuseau UTM, …) ne demande rien de plus : le GeoJSONSeq est toujours
écrit en longitude et latitude.

À partir de GeoJSONSeq :

| Vers | Commande |
|---|---|
| GeoPackage | `ogr2ogr -f GPKG data.gpkg out.geojsonl -nln LAYER` |
| Shapefile | `ogr2ogr -f "ESRI Shapefile" layer.shp out.geojsonl -nlt PROMOTE_TO_MULTI` |
| FlatGeobuf | `ogr2ogr -f FlatGeobuf layer.fgb out.geojsonl` |
| KML | `ogr2ogr -f KML layer.kml out.geojsonl` |
| Un système projeté | ajoutez `-t_srs EPSG:32198` (ou le code voulu) à n'importe laquelle de ces commandes |

Un Shapefile contient un seul genre de géométrie : une couche qui mêle des points et des lignes doit d'abord être séparée (`-where`, ou une
requête par genre avec [geo_kind](../functions/geo_types.md)). `-nlt PROMOTE_TO_MULTI` permet aux polygones et aux
multipolygones de partager un fichier.

## WKT et WKB {#wkt-and-wkb}

WKT et WKB sont conservés : c'est ainsi que les bases de données et beaucoup d'outils échangent une géométrie à la fois, dans une colonne
de texte ou d'octets.

| Format | Entrée | Sortie |
|---|---|---|
| WKT, EWKT | [st_geomfromtext, st_geomfromewkt](../functions/st_formats.md#st_geomfromtext) | [st_astext](../functions/st_output.md#st_astext), [st_asewkt](../functions/st_formats.md#st_asewkt) |
| WKB, EWKB | [st_geomfromwkb, st_geomfromewkb](../functions/st_binary.md#st_geomfromwkb-st_geomfromewkb) | [st_asbinary, st_asewkb, st_ashexewkb](../functions/st_binary.md#st_asbinary-st_asewkb-st_ashexewkb) |

Pour une couche entière, préférez GeoJSONSeq : les lecteurs WKT et WKB analysent en SuperSQL, ligne par ligne, et ne sont pas optimisés
pour la vitesse. Lisez une couche une fois et enregistrez-la en BSUP ; les requêtes suivantes n'analysent plus jamais le texte.

## Pris en charge par compatibilité, sans optimisation {#supported-for-compatibility-not-optimized}

Ces formats fonctionnent, avec des exemples vérifiés sur leurs pages, mais aucun effort ne va à leur vitesse : employez-les là où un outil ou un protocole
les demande, pas pour enregistrer ou déplacer une couche.

| Format | Fonctions | Remarque |
|---|---|---|
| KML | [st_askml](../functions/st_formats.md#st_askml) | en sortie seulement ; lisez le KML avec `ogr2ogr` |
| GML | [st_asgml](../functions/st_formats.md#st_asgml) | en sortie seulement ; lisez le GML avec `ogr2ogr` |
| Tuiles vectorielles Mapbox (MVT) | [st_tileenvelope, st_asmvtgeom](../functions/st_binary.md#st_tileenvelope), [geo_asmvt](../operators/geo_formats.md#geo_asmvt) | tuiles non compressées |
| Polylignes encodées | [st_asencodedpolyline, st_linefromencodedpolyline](../functions/st_binary.md#st_asencodedpolyline-st_linefromencodedpolyline) | |
| Geohash | [st_geohash, st_pointfromgeohash](../functions/st_formats.md#st_geohash) | aussi une clé de tri (voir [L'indexation spatiale à la manière de l'ADM](../../spatial-indexing.md#a-layer-sorted-by-a-spatial-key)) |

## Les autres lecteurs et écrivains {#the-other-readers-and-writers}

Rien n'est retiré. [st_assvg](../functions/st_formats.md#st_assvg) dessine une géométrie sous forme de tracé SVG ;
[geo_asflatgeobuf et geo_fromflatgeobuf](../operators/geo_formats.md) écrivent et lisent du FlatGeobuf en SuperSQL ; et
[geo_geoarrow_rows](../operators/geo_geoarrow.md) lit le GeoParquet écrit par GDAL avec des géométries GeoArrow, au moyen du
lecteur Parquet de SuperDB. Pour les fichiers FlatGeobuf, les recettes `ogr2ogr` ci-dessus sont la voie la plus simple.

## Vitesse des formats {#speed-of-the-formats}

[Bancs d'essai](../../benchmarks.md#geojson-and-geojsonseq-reading-and-writing) ne compare que GeoJSON et GeoJSONSeq ;
les autres formats sont laissés hors de la comparaison : convertissez-les avec `ogr2ogr` (plus haut). Le chargement d'un fichier entier dans chaque
format (GeoJSONSeq contre Shapefile, GeoPackage, FlatGeobuf et GeoParquet, conversion comprise) n'a pas encore été
mesuré.
