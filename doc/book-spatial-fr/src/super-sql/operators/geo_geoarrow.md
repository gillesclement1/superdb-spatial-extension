# geo_geoarrow_rows {#geo_geoarrow_rows}

*Opérateur*

Entrée GeoParquet : des géométries GeoArrow en GeoJSON

## Synopsis {#synopsis}

```
geo_geoarrow_rows <type>, <digits>, <rewind>
```
```
geo_geoarrow_rows  entrée:  lignes d'un fichier GeoParquet écrit par GDAL avec la géométrie en GeoArrow
                   sortie:  {...attributs, geometry: GeoJSON}   (sans la colonne geometry_bbox de GDAL)
```

Bibliothèque : `geoarrow.spq` (avec `geo-types.spq`, depuis la 2.0).  Équivalent dans PostGIS : aucun
(chargement des données, comme `ogr2ogr -f PostgreSQL` ou `shp2pgsql`).

## Description {#description}

SuperDB lit directement le Parquet.  Quand GDAL écrit la géométrie dans l'encodage GeoArrow
(`ogr2ogr -f Parquet -lco GEOMETRY_ENCODING=GEOARROW`), SuperDB la lit comme des tableaux imbriqués de records `{x, y}` :
`{x, y}` pour un point, `[{x, y}]` pour une ligne ou un multipoint, `[[{x, y}]]` pour un polygone ou une multiligne,
`[[[{x, y}]]]` pour un multipolygone.  `geo_from_geoarrow` change une telle valeur en géométrie (typée) du type `type`
(le type de la couche, que fixe `ogr2ogr -nlt`) ; null reste null.

- `digits` arrondit les coordonnées à ce nombre de décimales : 7 (environ 1 cm) correspond au GeoJSONSeq de GDAL en
  EPSG:4326 et à la grille de 1e-7 degré des prédicats ; -1 garde tous les chiffres.
- `rewind` à true oriente les polygones selon la RFC 7946 (anneaux extérieurs en sens antihoraire, trous en sens horaire),
  comme le fait GeoJSONSeq.  GDAL n'oriente pas les polygones GeoArrow.  Aucun opérateur de l'extension n'en a besoin
  (`geo_prepare_area` oriente lui-même ses arêtes, `geo_validate` accepte tout sens de parcours, les superficies
  additionnent des valeurs absolues) : il sert seulement à comparer avec un export GeoJSONSeq.

`geo_geoarrow_rows <type>, <digits>, <rewind>` applique la fonction [geo_from_geoarrow](../functions/geo_from_geoarrow.md) à la colonne `geometry` de chaque ligne et retire la
colonne `geometry_bbox` qu'ajoute GDAL.

Une conversion complète se fait en deux étapes : GDAL écrit la source, reprojetée en EPSG:4326, en GeoParquet avec la
géométrie en GeoArrow, et SuperDB en fait un fichier BSUP `{...attributs, geometry}` :

```
ogr2ogr -f Parquet -t_srs EPSG:4326 -nlt MULTIPOLYGON -lco GEOMETRY_ENCODING=GEOARROW regions.parquet regions.shp
super -I geo-types.spq -I geoarrow.spq -o regions.bsup -c "geo_geoarrow_rows 'MultiPolygon', 7, false" regions.parquet
```

Avec `digits` à 7, les coordonnées sont celles du GeoJSONSeq : avec GDAL 3.13, 8 000 positions reprojetées depuis
EPSG:32198 étaient toutes égales aux valeurs du Parquet arrondies à 7 décimales.

Dans l'autre sens, de SuperDB vers GDAL, écrivez du GeoJSONSeq (`super -j`) : les fichiers Parquet qu'écrit SuperDB n'ont
pas de métadonnées `geo`, et GDAL n'y voit donc pas de géométrie.

## Exemples {#examples}

---

Deux lignes telles que SuperDB les lit dans un fichier GeoParquet (écrites ici en SUP, la forme texte des mêmes valeurs) :

```mdtest-input ga.sup
{code:"W",geometry:[[[{x:-71.3,y:46.8},{x:-71.3,y:46.9},{x:-71.2,y:46.9},{x:-71.2,y:46.8},{x:-71.3,y:46.8}]]],geometry_bbox:{xmin:-71.3,ymin:46.8,xmax:-71.2,ymax:46.9}}
{code:"E",geometry:[[[{x:-71.2000000123,y:46.8},{x:-71.1,y:46.8},{x:-71.1,y:46.9},{x:-71.2000000123,y:46.8}]]],geometry_bbox:{xmin:-71.2,ymin:46.8,xmax:-71.1,ymax:46.9}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geoarrow.spq -s -c "geo_geoarrow_rows 'MultiPolygon', 7, false" ~/ga.sup
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type MultiPolygon={coordinates:[[[Position]]],bbox?:BBox,foreign?:super(all)}
{code:"W",geometry:{coordinates:[[[[-71.3,46.8],[-71.3,46.9],[-71.2,46.9],[-71.2,46.8],[-71.3,46.8]]]]}::MultiPolygon}
{code:"E",geometry:{coordinates:[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.8]]]]}::MultiPolygon}
```

Dans la ligne E, -71,2000000123 devient -71,2 : 7 décimales la placent sur la grille de 1e-7 degré, sur le sommet de W, et
`geometry_bbox` a disparu.  Avec `rewind` à false, les anneaux gardent l'ordre de GDAL (l'anneau de W est en sens horaire).
Le type n'est pas lu dans les données : un type moins profondément imbriqué que la colonne laisse des valeurs d'erreur dans
les coordonnées, et deux types de même profondeur (`Polygon` et `MultiLineString`) ne se distinguent pas.

## Voir aussi {#see-also}

- [Pilote Parquet de GDAL](https://gdal.org/drivers/vector/parquet.html), [GeoArrow](https://geoarrow.org)
- [geo_from_geoarrow](../functions/geo_from_geoarrow.md), [geo_utilities](geo_utilities.md), [st_astext, st_asgeojson](../functions/st_output.md)
