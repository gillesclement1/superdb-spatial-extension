# Formats de fichiers {#file-formats}

Cette page indique quel format employer pour faire entrer une couche dans SuperDB et l'en faire sortir, et ce que
deviennent les autres formats.

En bref :
- **GeoJSONSeq est le format d'échange recommandé** : une entité GeoJSON par ligne, que SuperDB lit et écrit comme du
  JSON ordinaire.
- **L'outil `ogr2ogr` de GDAL convertit tous les autres formats** (Shapefile, GeoPackage, KML, FlatGeobuf, GML, File
  Geodatabase, …) en GeoJSONSeq, et inversement.
- **WKT et WKB restent offerts**, pour échanger une géométrie à la fois avec des bases de données et d'autres outils.
- **KML, GML, MVT, les polylignes encodées et le geohash sont pris en charge par compatibilité, sans optimisation.**
- **Aucune fonction n'est retirée.**

## GeoJSONSeq {#geojsonseq}

GeoJSONSeq ([RFC 8142](https://www.rfc-editor.org/rfc/rfc8142)) est une suite d'entités GeoJSON
([RFC 7946](https://www.rfc-editor.org/rfc/rfc7946)), une par ligne, en longitude et en latitude WGS 84 :

```
{"type":"Feature","properties":{"name":"A","n":1},"geometry":{"type":"Point","coordinates":[-71.2,46.8]}}
{"type":"Feature","properties":{"name":"B","n":2},"geometry":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.2,46.9]]}}
```

Nous le recommandons parce qu'il correspond déjà à la forme native de l'extension :
- **Aucun analyseur en SuperSQL.** Le lecteur JSON de SuperDB lit chaque ligne, et la géométrie qu'il produit est une
  valeur GeoJSON que chaque fonction de l'extension accepte telle quelle (voir [Types](../types.md)). Les formats
  textuels présentés plus bas passent au contraire par des fonctions d'analyse écrites en SuperSQL, ligne par ligne.
- **Un flux.** Comme chaque ligne contient une entité, on peut couper, concaténer et filtrer un fichier avec les
  outils de traitement de lignes, et le lire en une seule passe, sans attendre de crochet fermant (contrairement à une
  `FeatureCollection`).
- **Un système de coordonnées fixé.** Le RFC 7946 n'admet que la longitude et la latitude WGS 84, ce qu'attend
  justement l'extension.
- **GDAL le lit et l'écrit.** Tout format que GDAL connaît se trouve donc à une commande `ogr2ogr` près.

Lisons un fichier GeoJSONSeq, gardons ses propriétés sous forme de champs, et enregistrons la couche en BSUP :

```sh
super -i json -o layer.bsup -c "values {...properties, geometry}" layer.geojsonl
```

Avec la bibliothèque, le même chargement peut aussi typer les géométries (voir
[Requêtes sur les géométries typées](../typed-geometries.md)) et enregistrer leurs boîtes englobantes (voir
[La boîte englobante enregistrée](../functions/st_bbox.md#the-stored-bounding-box)) :

```sh
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -i json -o layer.bsup \
  -c "values {...properties, geometry:st_addbbox(geo_typed(geometry))}" layer.geojsonl
```

Pour réécrire une couche en GeoJSONSeq, employez `-j` (JSON orienté ligne). Une géométrie typée n'a pas de membre
`type` : reconvertissez-la d'abord en GeoJSON avec [geo_untyped](../functions/geo_types.md) :

```sh
super -I geo-types.spq -j \
  -c "from layer.bsup | values {type:'Feature', properties:{name, n}, geometry:geo_untyped(geometry)}" > out.geojsonl
```

Écrivez le fichier sans séparateur d'enregistrements. Le réglage par défaut de GDAL (`-lco RS=NO`) produit une valeur
JSON par ligne, que SuperDB sait lire. Avec `-lco RS=YES`, GDAL commence chaque ligne par le caractère `0x1E`, qui
n'est pas du JSON.

## Recettes avec ogr2ogr {#recipes-with-ogr2ogr}

L'outil `ogr2ogr` de [GDAL](https://gdal.org) convertit le GeoJSONSeq en d'autres formats, et inversement. Quand il
écrit du GeoJSONSeq, il reprojette en longitude et en latitude WGS 84 et écrit 7 décimales, soit environ 1 cm, la
grille des prédicats. Ces deux comportements sont des réglages par défaut (`-lco COORDINATE_PRECISION=7`), vérifiés
avec GDAL 3.13.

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

`ogrinfo data.gpkg` énumère les couches d'un fichier qui en contient plusieurs. Certains formats ajoutent leurs propres
champs : KML ajoute `id`, `tessellate`, `extrude` et `visibility` (et son `name` devient `Name`), GML ajoute un
`gml_id`. Gardez les champs voulus avec `-select`. Une source projetée (EPSG:32198, un fuseau UTM, …) n'exige rien de
plus, car le GeoJSONSeq est toujours écrit en longitude et en latitude.

À partir de GeoJSONSeq :

| Destination | Commande |
|---|---|
| GeoPackage | `ogr2ogr -f GPKG data.gpkg out.geojsonl -nln LAYER` |
| Shapefile | `ogr2ogr -f "ESRI Shapefile" layer.shp out.geojsonl -nlt PROMOTE_TO_MULTI` |
| FlatGeobuf | `ogr2ogr -f FlatGeobuf layer.fgb out.geojsonl` |
| KML | `ogr2ogr -f KML layer.kml out.geojsonl` |
| Un système projeté | ajoutez `-t_srs EPSG:32198` (ou le code voulu) à n'importe laquelle de ces commandes |

Un Shapefile ne contient qu'un seul genre de géométrie. Séparez donc d'abord une couche qui mêle des points et des
lignes (avec `-where`, ou avec une requête par genre fondée sur [geo_kind](../functions/geo_types.md)).
`-nlt PROMOTE_TO_MULTI` permet aux polygones et aux multipolygones de cohabiter dans un même fichier.

## WKT et WKB {#wkt-and-wkb}

WKT et WKB restent offerts : c'est ainsi que les bases de données et beaucoup d'outils échangent une géométrie à la
fois, dans une colonne de texte ou d'octets.

| Format | Entrée | Sortie |
|---|---|---|
| WKT, EWKT | [st_geomfromtext, st_geomfromewkt](../functions/st_formats.md#st_geomfromtext) | [st_astext](../functions/st_output.md#st_astext), [st_asewkt](../functions/st_formats.md#st_asewkt) |
| WKB, EWKB | [st_geomfromwkb, st_geomfromewkb](../functions/st_binary.md#st_geomfromwkb-st_geomfromewkb) | [st_asbinary, st_asewkb, st_ashexewkb](../functions/st_binary.md#st_asbinary-st_asewkb-st_ashexewkb) |

Pour une couche entière, préférez GeoJSONSeq : les lecteurs WKT et WKB analysent le texte en SuperSQL, ligne par
ligne, et ne sont pas optimisés pour la vitesse. Lisez la couche une fois et enregistrez-la en BSUP ; les requêtes
suivantes n'auront plus jamais à analyser le texte.

## Pris en charge par compatibilité, sans optimisation {#supported-for-compatibility-not-optimized}

Ces formats fonctionnent, et leurs pages en donnent des exemples vérifiés, mais nous ne cherchons pas à les rendre
rapides. Employez-les là où un outil ou un protocole les exige, et non pour enregistrer ou déplacer une couche.

| Format | Fonctions | Remarque |
|---|---|---|
| KML | [st_askml](../functions/st_formats.md#st_askml) | en sortie seulement ; lisez le KML avec `ogr2ogr` |
| GML | [st_asgml](../functions/st_formats.md#st_asgml) | en sortie seulement ; lisez le GML avec `ogr2ogr` |
| Tuiles vectorielles Mapbox (MVT) | [st_tileenvelope, st_asmvtgeom](../functions/st_binary.md#st_tileenvelope), [geo_asmvt](../operators/geo_formats.md#geo_asmvt) | tuiles non compressées |
| Polylignes encodées | [st_asencodedpolyline, st_linefromencodedpolyline](../functions/st_binary.md#st_asencodedpolyline-st_linefromencodedpolyline) | |
| Geohash | [st_geohash, st_pointfromgeohash](../functions/st_formats.md#st_geohash) | sert aussi de clé de tri (voir [L'indexation spatiale à la manière de l'ADM](../../spatial-indexing.md#a-layer-sorted-by-a-spatial-key)) |

## Les autres lecteurs et écrivains {#the-other-readers-and-writers}

Rien n'est retiré. [st_assvg](../functions/st_formats.md#st_assvg) dessine une géométrie sous forme de tracé SVG ;
[geo_asflatgeobuf et geo_fromflatgeobuf](../operators/geo_formats.md) écrivent et lisent du FlatGeobuf en SuperSQL ;
[geo_geoarrow_rows](../operators/geo_geoarrow.md) lit, au moyen du lecteur Parquet de SuperDB, le GeoParquet que GDAL
écrit avec des géométries GeoArrow. Pour les fichiers FlatGeobuf, les recettes `ogr2ogr` présentées plus haut restent
la voie la plus simple.

## Vitesse des formats {#speed-of-the-formats}

Les [Bancs d'essai](../../benchmarks.md#geojson-and-geojsonseq-reading-and-writing) ne comparent que GeoJSON et
GeoJSONSeq ; ils laissent les autres formats de côté, puisqu'on les convertit avec `ogr2ogr` (voir plus haut). Nous
n'avons pas encore mesuré le chargement d'un fichier entier dans chaque format (GeoJSONSeq face à Shapefile,
GeoPackage, FlatGeobuf et GeoParquet, conversion comprise).
