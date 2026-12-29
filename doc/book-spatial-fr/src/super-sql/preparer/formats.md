# Formats de fichiers {#file-formats}

Cette page indique le format à employer pour charger une couche dans SuperDB et pour l'en exporter, ainsi que la
façon dont les autres formats sont pris en charge.

Synthèse :
- **GeoJSONSeq est le format d'échange recommandé** : une entité GeoJSON par ligne, que SuperDB lit et écrit comme du
  JSON ordinaire.
- **L'outil `ogr2ogr` de GDAL convertit tous les autres formats** (Shapefile, GeoPackage, KML, FlatGeobuf, GML, File
  Geodatabase, …) en GeoJSONSeq, et inversement.
- **WKT et WKB demeurent disponibles** pour échanger une géométrie à la fois avec des bases de données et d'autres
  outils.
- **KML, GML, MVT, les polylignes encodées et le geohash sont pris en charge par compatibilité, sans optimisation.**
- **Aucune fonction n'est retirée.**

## GeoJSONSeq {#geojsonseq}

GeoJSONSeq ([RFC 8142](https://www.rfc-editor.org/rfc/rfc8142)) est une suite d'entités GeoJSON
([RFC 7946](https://www.rfc-editor.org/rfc/rfc7946)), une par ligne, en longitude et en latitude WGS 84 :

```
{"type":"Feature","properties":{"name":"A","n":1},"geometry":{"type":"Point","coordinates":[-71.2,46.8]}}
{"type":"Feature","properties":{"name":"B","n":2},"geometry":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.2,46.9]]}}
```

Ce format est recommandé parce qu'il correspond déjà à la représentation native de l'extension :
- **Aucun analyseur syntaxique en SuperSQL.** Le lecteur JSON de SuperDB lit chaque ligne, et la géométrie qu'il produit
  est une valeur GeoJSON que toutes les fonctions de l'extension acceptent telle quelle (voir [Types](../types.md)). Les
  formats textuels présentés plus bas exigent au contraire des fonctions d'analyse syntaxique écrites en SuperSQL,
  appliquées ligne par ligne.
- **Un flux.** Comme chaque ligne contient une entité, un fichier peut être découpé, concaténé et filtré avec les
  outils de traitement ligne à ligne, et lu en une seule passe, sans attendre un crochet fermant (contrairement à une
  `FeatureCollection`).
- **Un système de référence de coordonnées fixe.** Le RFC 7946 n'admet que la longitude et la latitude WGS 84, ce
  qui correspond précisément à ce qu'attend l'extension.
- **GDAL le lit et l'écrit.** Tout format reconnu par GDAL est donc accessible au moyen d'une seule commande
  `ogr2ogr`.

L'exemple suivant lit un fichier GeoJSONSeq, conserve ses propriétés sous forme de champs et enregistre la couche
au format BSUP :

```sh
super -i json -o layer.bsup -c "values {...properties, geometry}" layer.geojsonl
```

Avec la bibliothèque, le même chargement peut aussi typer les géométries (voir
[Requêtes sur les géométries typées](../typed-geometries.md)) et enregistrer leurs rectangles englobants (voir
[Le rectangle englobant enregistré](../functions/st_bbox.md#the-stored-bounding-box)) :

```sh
super -i json -o layer.bsup \
  -c "import spatial values {...properties, geometry:spatial.addbbox(spatial.typed(geometry))}" layer.geojsonl
```

Pour exporter une couche en GeoJSONSeq, employez `-j` (JSON délimité par des sauts de ligne). Une géométrie typée
n'a pas de membre `type` : reconvertissez-la d'abord en GeoJSON avec [spatial.untyped](../functions/geo_types.md) :

```sh
super -j \
  -c "import spatial from layer.bsup | values {type:'Feature', properties:{name, n}, geometry:spatial.untyped(geometry)}" > out.geojsonl
```

Écrivez le fichier sans séparateur d'enregistrements. Le réglage par défaut de GDAL (`-lco RS=NO`) produit une valeur
JSON par ligne, que SuperDB peut lire. Avec `-lco RS=YES`, GDAL fait précéder chaque ligne du caractère `0x1E`, qui
n'est pas du JSON valide.

## Recettes avec ogr2ogr {#recipes-with-ogr2ogr}

L'outil `ogr2ogr` de [GDAL](https://gdal.org) convertit le GeoJSONSeq en d'autres formats, et inversement. Lorsqu'il
écrit du GeoJSONSeq, il reprojette les coordonnées en longitude et en latitude WGS 84 et écrit 7 décimales, soit
environ 1 cm, ce qui correspond à la grille de calcul des prédicats. Ces deux comportements sont des réglages par
défaut (`-lco COORDINATE_PRECISION=7`), vérifiés avec GDAL 3.13.

Vers GeoJSONSeq :

| Source | Commande |
|---|---|
| Shapefile | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.shp` |
| GeoPackage, une couche | `ogr2ogr -f GeoJSONSeq layer.geojsonl data.gpkg LAYER` |
| GeoPackage, certains champs et certaines lignes | `ogr2ogr -f GeoJSONSeq layer.geojsonl data.gpkg LAYER -select name,code -where "code > 100"` |
| KML | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.kml` |
| FlatGeobuf | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.fgb` |
| GML | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.gml` |
| File Geodatabase | `ogr2ogr -f GeoJSONSeq layer.geojsonl data.gdb LAYER` |
| GeoParquet | `ogr2ogr -f GeoJSONSeq layer.geojsonl layer.parquet` (ou lecture directe, plus bas) |
| Esri JSON (le `f=json` d'un serveur) | `ogr2ogr -f GeoJSONSeq layer.geojsonl ESRIJSON:layer.json` |

`ogrinfo data.gpkg` énumère les couches d'un fichier qui en contient plusieurs. Certains formats ajoutent des champs qui
leur sont propres : KML ajoute `id`, `tessellate`, `extrude` et `visibility` (et son `name` devient `Name`), GML ajoute
un `gml_id`. Conservez les champs voulus avec `-select`. Une source projetée (EPSG:32198, un fuseau UTM, …) n'exige
aucune option supplémentaire, car le GeoJSONSeq est toujours écrit en longitude et en latitude.

À partir de GeoJSONSeq :

| Destination | Commande |
|---|---|
| GeoPackage | `ogr2ogr -f GPKG data.gpkg out.geojsonl -nln LAYER` |
| Shapefile | `ogr2ogr -f "ESRI Shapefile" layer.shp out.geojsonl -nlt PROMOTE_TO_MULTI` |
| FlatGeobuf | `ogr2ogr -f FlatGeobuf layer.fgb out.geojsonl` |
| KML | `ogr2ogr -f KML layer.kml out.geojsonl` |
| Un système projeté | ajoutez `-t_srs EPSG:32198` (ou le code voulu) à n'importe laquelle de ces commandes |

Un Shapefile ne contient qu'un seul type de géométrie. Une couche qui combine des points et des lignes doit donc
d'abord être scindée (avec `-where`, ou avec une requête par type fondée sur [spatial.kindof](../functions/geo_types.md)).
`-nlt PROMOTE_TO_MULTI` permet aux polygones et aux multipolygones de cohabiter dans un même fichier.

## WKT et WKB {#wkt-and-wkb}

WKT et WKB demeurent disponibles : ce sont les formats par lesquels les bases de données et de nombreux outils
échangent une géométrie à la fois, dans une colonne de texte ou d'octets.

| Format | Entrée | Sortie |
|---|---|---|
| WKT, EWKT | [spatial.geomfromtext, spatial.geomfromewkt](../functions/st_formats.md#spatialgeomfromtext) | [spatial.astext](../functions/st_output.md#spatialastext), [spatial.asewkt](../functions/st_formats.md#spatialasewkt) |
| WKB, EWKB | [spatial.geomfromwkb, spatial.geomfromewkb](../functions/st_binary.md#spatialgeomfromwkb-spatialgeomfromewkb) | [spatial.asbinary, spatial.asewkb, spatial.ashexewkb](../functions/st_binary.md#spatialasbinary-spatialasewkb-spatialashexewkb) |

Pour une couche entière, préférez GeoJSONSeq : les lecteurs WKT et WKB analysent le texte en SuperSQL, ligne par
ligne, et ne sont pas optimisés pour la performance. Lisez la couche une seule fois et enregistrez-la au format BSUP ;
les requêtes suivantes n'auront plus à analyser le texte.

## Pris en charge par compatibilité, sans optimisation {#supported-for-compatibility-not-optimized}

Ces formats sont fonctionnels, et leurs pages en donnent des exemples vérifiés, mais leur performance ne fait pas
l'objet d'une optimisation. Employez-les lorsqu'un outil ou un protocole les exige, et non pour enregistrer ou
transférer une couche.

| Format | Fonctions | Remarque |
|---|---|---|
| KML | [spatial.askml](../functions/st_formats.md#spatialaskml) | en sortie seulement ; lisez le KML avec `ogr2ogr` |
| GML | [spatial.asgml](../functions/st_formats.md#spatialasgml) | en sortie seulement ; lisez le GML avec `ogr2ogr` |
| Tuiles vectorielles Mapbox (MVT) | [spatial.tileenvelope, spatial.asmvtgeom](../functions/st_binary.md#spatialtileenvelope), [spatial.asmvt](../operators/geo_formats.md#spatialasmvt) | tuiles non compressées |
| Polylignes encodées | [spatial.asencodedpolyline, spatial.linefromencodedpolyline](../functions/st_binary.md#spatialasencodedpolyline-spatiallinefromencodedpolyline) | |
| Geohash | [spatial.geohash, spatial.pointfromgeohash](../functions/st_formats.md#spatialgeohash) | sert aussi de clé de tri (voir [L'indexation spatiale à la manière de l'ADM](../../spatial-indexing.md#a-layer-sorted-by-a-spatial-key)) |

## Les autres formats, en lecture et en écriture {#the-other-readers-and-writers}

Aucune fonction n'est retirée. [spatial.assvg](../functions/st_formats.md#spatialassvg) dessine une géométrie sous forme de tracé
SVG ; [spatial.asflatgeobuf et spatial.fromflatgeobuf](../operators/geo_formats.md) écrivent et lisent du FlatGeobuf en
SuperSQL ; [spatial.geoarrow_rows](../operators/geo_geoarrow.md) lit, au moyen du lecteur Parquet de SuperDB, le GeoParquet
que GDAL écrit avec des géométries GeoArrow. Pour les fichiers FlatGeobuf, les recettes `ogr2ogr` présentées plus haut
demeurent la méthode la plus simple.

## Vitesse des formats {#speed-of-the-formats}

Les [Bancs d'essai](../../benchmarks.md#geojson-and-geojsonseq-reading-and-writing) ne comparent que GeoJSON et
GeoJSONSeq ; ils excluent les autres formats, puisque ceux-ci sont convertis avec `ogr2ogr` (voir plus haut). Le
chargement d'un fichier entier dans chaque format n'a pas encore été mesuré (GeoJSONSeq face à Shapefile,
GeoPackage, FlatGeobuf et GeoParquet, conversion comprise).
