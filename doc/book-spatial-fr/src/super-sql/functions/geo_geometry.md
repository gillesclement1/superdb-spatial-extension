# Outils pour les polygones {#polygon-helpers}

*Fonctions*

Normaliser un polygone en multipolygone, et sa boîte englobante

## Synopsis {#synopsis}

```
geo_to_multipolygon(g geometry) -> MultiPolygon
geo_bbox(g Polygon | MultiPolygon) -> {xmin, ymin, xmax, ymax: float64}
```

Bibliothèque : `geo.spq` (avec `geo-types.spq`).  Équivalents dans PostGIS : `ST_Multi(geom)`, `Box2D(geom)` / `ST_XMin` …

## Description {#description}

<a id="geo_to_multipolygon"></a>`geo_to_multipolygon` convertit un `Polygon` en un `MultiPolygon` d'une seule partie, garde
un `MultiPolygon` tel quel et null comme null ; toute autre valeur est une erreur.  Un seul type de géométrie par table évite les types
mixtes (`Polygon | MultiPolygon`) dans les opérateurs.

<a id="geo_bbox"></a>`geo_bbox` est la boîte englobante d'un polygone ou d'un multipolygone, sous forme d'enregistrement (null pour null ; une erreur pour un autre type ou un polygone vide).
Placez ses champs à côté de la géométrie (`{...this, ...geo_bbox(geometry)}`) et un test sur les boîtes devient quatre
comparaisons, qu'une `join` peut utiliser avant un test exact.

Pour un fichier entier de polygones, l'opérateur [geo_polygons](../operators/geo_utilities.md#geo_polygons) applique les deux
et ajoute un `fid` unique.

Différences avec PostGIS : la boîte est un enregistrement en degrés, pas un type `box2d`.

## Exemples {#examples}

---

Les deux fonctions comme fonctions scalaires, en SQL :

```mdtest-input polys.json
{"code":"W","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"code":"E","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.8]]]]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "
  SELECT code, geo_to_multipolygon(geometry).type AS type, geo_bbox(geometry).xmax AS xmax
  FROM '$HOME/polys.json' ORDER BY code"
```
```mdtest-output
{code:"E",type:"MultiPolygon",xmax:-71.1}
{code:"W",type:"MultiPolygon",xmax:-71.2}
```

---

L'étendue d'une couche, à partir des boîtes et des agrégats propres à SuperSQL :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "
  values geo_bbox(geometry)
  | aggregate xmin:=min(xmin), ymin:=min(ymin), xmax:=max(xmax), ymax:=max(ymax)" ~/polys.json
```
```mdtest-output
{xmin:-71.3,ymin:46.8,xmax:-71.1,ymax:46.9}
```

L'étendue est exacte : le minimum des minimums et le maximum des maximums.  Comme toutes les boîtes ici, elle est le
minimum et le maximum des longitudes : un polygone qui traverse l'antiméridien (de 179,9° à -179,9°) reçoit une boîte de
-179,9 à 179,9, presque le monde entier.

## Voir aussi {#see-also}

- [geo_polygons, geo_box_cells, geo_point_cells](../operators/geo_utilities.md), [st_xmin, st_envelope](st_bbox.md), [st_multi](st_constructors.md#st_multi)
