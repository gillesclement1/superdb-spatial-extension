# spatial.from_geoarrow {#spatialfrom_geoarrow}

*Fonction*

Convertit en GeoJSON une géométrie GeoArrow, telle que SuperDB la lit dans un fichier GeoParquet

## Synopsis {#synopsis}

```
spatial.from_geoarrow(g, type string, digits int, rewind bool) -> geometry
```

Bibliothèque : `geoarrow.spq` (avec `geo-types.spq`, depuis la 2.0). Équivalent PostGIS : aucun ; il s'agit d'une
étape de chargement des données, comme `ogr2ogr -f PostgreSQL` ou `shp2pgsql`.

## Description {#description}

Quand GDAL écrit la géométrie dans l'encodage GeoArrow (`ogr2ogr -f Parquet -lco GEOMETRY_ENCODING=GEOARROW`),
SuperDB la lit sous forme de tableaux imbriqués d'enregistrements `{x, y}` : `{x, y}` pour un point, `[{x, y}]` pour
une ligne ou un multipoint, `[[{x, y}]]` pour un polygone ou une multiligne, `[[[{x, y}]]]` pour un multipolygone.
`spatial.from_geoarrow` convertit une telle valeur en géométrie de forme typée, du type `type` : le type de géométrie
de la couche, défini par l'option `ogr2ogr -nlt`. Une valeur null reste null.

- `digits` arrondit les coordonnées à ce nombre de décimales. La valeur 7 (environ 1 cm) correspond au GeoJSONSeq de
  GDAL en EPSG:4326 et à la grille de 1e-7 degré des prédicats ; -1 conserve toutes les décimales.
- `rewind` à true oriente les polygones selon le RFC 7946 (anneaux extérieurs dans le sens antihoraire, trous dans
  le sens horaire), comme le fait GeoJSONSeq. Aucun opérateur de l'extension ne requiert cette orientation :
  ce paramètre sert uniquement à comparer le résultat avec un export GeoJSONSeq.

Pour convertir un fichier entier, l'opérateur [spatial.geoarrow_rows](../operators/geo_geoarrow.md) applique la fonction
à chaque ligne.

## Exemples {#examples}

---

Avec `rewind` à true, l'anneau extérieur, orienté dans le sens horaire, est inversé (RFC 7946) :

```mdtest-input ga.sup
{code:"W",geometry:[[[{x:-71.3,y:46.8},{x:-71.3,y:46.9},{x:-71.2,y:46.9},{x:-71.2,y:46.8},{x:-71.3,y:46.8}]]]}
```

```mdtest-command dir=lib
super -s -c "import spatial
  SELECT code, spatial.from_geoarrow(geometry, 'MultiPolygon', 7, true) AS geometry
  FROM '$HOME/ga.sup'"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.MultiPolygon"={coordinates:[[["spatial.Position"]]],bbox?:"spatial.BBox",foreign?:super(all)}
{code:"W",geometry:{coordinates:[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}::spatial.MultiPolygon}
```

Les cinq mêmes positions figurent dans l'ordre inverse : seul le sens de parcours a changé. Comme dans
l'enregistrement GeoArrow, le premier anneau de chaque polygone est traité comme l'anneau extérieur, et les autres
comme des trous. Un anneau de superficie nulle reste tel quel, et les autres types ne sont pas réorientés.

## Voir aussi {#see-also}

- [spatial.geoarrow_rows](../operators/geo_geoarrow.md), [spatial.astext, spatial.asgeojson](st_output.md)
- [Pilote Parquet de GDAL](https://gdal.org/drivers/vector/parquet.html), [GeoArrow](https://geoarrow.org)
