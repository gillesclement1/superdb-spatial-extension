# spatial.geoarrow_rows {#spatialgeoarrow_rows}

*Opérateur*

Convertit en GeoJSON les géométries GeoArrow d'un fichier GeoParquet

## Synopsis {#synopsis}

```
spatial.geoarrow_rows <type>, <digits>, <rewind>
```
```
spatial.geoarrow_rows  entrée:  lignes d'un fichier GeoParquet écrit par GDAL avec la géométrie en GeoArrow
                   sortie:  {...attributs, geometry: GeoJSON}   (sans la colonne geometry_bbox de GDAL)
```

Bibliothèque : `geoarrow.spq` (avec `geo-types.spq`, depuis la 2.0). Équivalent PostGIS : aucun ; il s'agit d'une
étape de chargement des données, comme `ogr2ogr -f PostgreSQL` ou `shp2pgsql`.

## Description {#description}

SuperDB lit directement le format Parquet. Quand GDAL écrit la géométrie dans l'encodage GeoArrow
(`ogr2ogr -f Parquet -lco GEOMETRY_ENCODING=GEOARROW`), SuperDB la lit sous forme de tableaux imbriqués de records
`{x, y}` : `{x, y}` pour un point, `[{x, y}]` pour une ligne ou un multipoint, `[[{x, y}]]` pour un polygone ou une
multiligne, `[[[{x, y}]]]` pour un multipolygone. `spatial.from_geoarrow` convertit une telle valeur en géométrie
(typée) du type `type`, c'est-à-dire le type de la couche, que fixe `ogr2ogr -nlt`. Une valeur null reste null.

- `digits` arrondit les coordonnées à ce nombre de décimales. La valeur 7 (environ 1 cm) correspond au GeoJSONSeq de
  GDAL en EPSG:4326 et à la grille de 1e-7 degré des prédicats ; -1 garde tous les chiffres.
- `rewind` à true oriente les polygones selon le RFC 7946 (anneaux extérieurs dans le sens antihoraire, trous dans
  le sens horaire), comme le fait GeoJSONSeq. GDAL n'oriente pas les polygones GeoArrow. Aucun opérateur de
  l'extension ne l'exige : `spatial.prepare_area` oriente lui-même ses arêtes, `spatial.validate` accepte tout sens de
  parcours, et les superficies additionnent des valeurs absolues. Ce paramètre sert seulement à comparer le résultat
  avec un export GeoJSONSeq.

`spatial.geoarrow_rows <type>, <digits>, <rewind>` applique la fonction
[spatial.from_geoarrow](../functions/geo_from_geoarrow.md) à la colonne `geometry` de chaque ligne, puis retire la colonne
`geometry_bbox` qu'ajoute GDAL.

Une conversion complète se fait en deux étapes. GDAL écrit d'abord la source, reprojetée en EPSG:4326, en
GeoParquet avec la géométrie en GeoArrow ; SuperDB en tire ensuite un fichier BSUP `{...attributs, geometry}` :

```
ogr2ogr -f Parquet -t_srs EPSG:4326 -nlt MULTIPOLYGON -lco GEOMETRY_ENCODING=GEOARROW regions.parquet regions.shp
super -o regions.bsup -c "import spatial spatial.geoarrow_rows 'MultiPolygon', 7, false" regions.parquet
```

Avec `digits` à 7, les coordonnées sont identiques à celles du GeoJSONSeq : avec GDAL 3.13, 8 000 positions
reprojetées depuis EPSG:32198 étaient toutes égales aux valeurs du Parquet arrondies à 7 décimales.

Dans l'autre sens, de SuperDB vers GDAL, écrivez du GeoJSONSeq (`super -j`). En effet, les fichiers Parquet
qu'écrit SuperDB n'ont pas de métadonnées `geo` : GDAL n'y voit donc aucune géométrie.

## Exemples {#examples}

---

Prenons deux lignes telles que SuperDB les lit dans un fichier GeoParquet, écrites ici en SUP, la forme texte des mêmes valeurs :

```mdtest-input ga.sup
{code:"W",geometry:[[[{x:-71.3,y:46.8},{x:-71.3,y:46.9},{x:-71.2,y:46.9},{x:-71.2,y:46.8},{x:-71.3,y:46.8}]]],geometry_bbox:{xmin:-71.3,ymin:46.8,xmax:-71.2,ymax:46.9}}
{code:"E",geometry:[[[{x:-71.2000000123,y:46.8},{x:-71.1,y:46.8},{x:-71.1,y:46.9},{x:-71.2000000123,y:46.8}]]],geometry_bbox:{xmin:-71.2,ymin:46.8,xmax:-71.1,ymax:46.9}}
```

```mdtest-command dir=lib
super -s -c "import spatial spatial.geoarrow_rows 'MultiPolygon', 7, false" ~/ga.sup
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.MultiPolygon"={coordinates:[[["spatial.Position"]]],bbox?:"spatial.BBox",foreign?:super(all)}
{code:"W",geometry:{coordinates:[[[[-71.3,46.8],[-71.3,46.9],[-71.2,46.9],[-71.2,46.8],[-71.3,46.8]]]]}::spatial.MultiPolygon}
{code:"E",geometry:{coordinates:[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.8]]]]}::spatial.MultiPolygon}
```

Dans la ligne E, -71,2000000123 devient -71,2 : l'arrondi à 7 décimales place ce sommet sur la grille de 1e-7 degré, où
il coïncide avec le sommet de W. La colonne `geometry_bbox` a disparu. Avec `rewind` à false, les anneaux gardent
l'ordre de GDAL (l'anneau de W est orienté dans le sens horaire). L'opérateur ne déduit pas le type des données : un
type moins profondément imbriqué que la colonne laisse des valeurs d'erreur dans les coordonnées, et deux types de même
profondeur (`Polygon` et `MultiLineString`) restent indiscernables.

## Voir aussi {#see-also}

- [Pilote Parquet de GDAL](https://gdal.org/drivers/vector/parquet.html), [GeoArrow](https://geoarrow.org)
- [spatial.from_geoarrow](../functions/geo_from_geoarrow.md), [geo_utilities](geo_utilities.md), [spatial.astext, spatial.asgeojson](../functions/st_output.md)
