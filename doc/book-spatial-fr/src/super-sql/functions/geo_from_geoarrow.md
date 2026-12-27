# geo_from_geoarrow {#geo_from_geoarrow}

*Fonction*

Une géométrie GeoArrow, telle que SuperDB la lit dans un fichier GeoParquet, convertie en GeoJSON

## Synopsis {#synopsis}

```
geo_from_geoarrow(g, type string, digits int, rewind bool) -> geometry
```

Bibliothèque : `geoarrow.spq` (avec `geo-types.spq`, depuis la 2.0).  Équivalent dans PostGIS : aucun (chargement des données, comme `ogr2ogr -f PostgreSQL` ou `shp2pgsql`).

## Description {#description}

Quand GDAL écrit la géométrie dans l'encodage GeoArrow (`ogr2ogr -f Parquet -lco GEOMETRY_ENCODING=GEOARROW`),
SuperDB la lit comme des tableaux imbriqués d'enregistrements `{x, y}` : `{x, y}` pour un point, `[{x, y}]` pour une ligne ou un
multipoint, `[[{x, y}]]` pour un polygone ou une multiligne, `[[[{x, y}]]]` pour un multipolygone.  `geo_from_geoarrow`
convertit une telle valeur en une géométrie (typée) du type `type` (le type de la couche, que fixe `ogr2ogr -nlt`) ; null
reste null.

- `digits` arrondit les coordonnées à ce nombre de décimales : 7 (environ 1 cm) correspond au GeoJSONSeq de GDAL en EPSG:4326
  et à la grille de 1e-7 degré des prédicats ; -1 garde tous les chiffres.
- `rewind` à true oriente les polygones selon le RFC 7946 (anneaux extérieurs dans le sens antihoraire, trous dans le sens horaire), comme le fait
  GeoJSONSeq.  Aucun opérateur de l'extension n'en a besoin : il sert seulement à comparer avec un export GeoJSONSeq.

Pour un fichier entier, l'opérateur [geo_geoarrow_rows](../operators/geo_geoarrow.md) l'applique à chaque ligne.

## Exemples {#examples}

---

Avec `rewind` à true, l'anneau extérieur orienté dans le sens horaire est inversé (RFC 7946) :

```mdtest-input ga.sup
{code:"W",geometry:[[[{x:-71.3,y:46.8},{x:-71.3,y:46.9},{x:-71.2,y:46.9},{x:-71.2,y:46.8},{x:-71.3,y:46.8}]]]}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geoarrow.spq -s -c "
  SELECT code, geo_from_geoarrow(geometry, 'MultiPolygon', 7, true) AS geometry
  FROM '$HOME/ga.sup'"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type MultiPolygon={coordinates:[[[Position]]],bbox?:BBox,foreign?:super(all)}
{code:"W",geometry:{coordinates:[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}::MultiPolygon}
```

Les cinq mêmes positions reviennent dans l'ordre inverse : seul le sens de parcours a changé.  Le premier anneau de chaque
polygone est pris comme anneau extérieur et les autres comme trous, comme GeoArrow les enregistre ; un anneau de superficie nulle reste
tel quel, et les autres types ne sont pas réorientés.

## Voir aussi {#see-also}

- [geo_geoarrow_rows](../operators/geo_geoarrow.md), [st_astext, st_asgeojson](st_output.md)
- [GDAL Parquet driver](https://gdal.org/drivers/vector/parquet.html), [GeoArrow](https://geoarrow.org)
