# Outils pour les polygones {#polygon-helpers}

*Fonctions*

Normaliser un polygone en multipolygone et calculer son rectangle englobant

## Synopsis {#synopsis}

```
spatial.to_multipolygon(g geometry) -> MultiPolygon
spatial.bbox(g Polygon | MultiPolygon) -> {xmin, ymin, xmax, ymax: float64}
```

Bibliothèque : `geo.spq` (avec `geo-types.spq`). Équivalents PostGIS : `ST_Multi(geom)`, `Box2D(geom)` / `ST_XMin` …

## Description {#description}

<a id="geo_to_multipolygon"></a>`spatial.to_multipolygon` convertit un `Polygon` en `MultiPolygon` d'une seule partie,
laisse un `MultiPolygon` tel quel et renvoie null pour null ; toute autre valeur produit une erreur. Avec un seul
type de géométrie par table, les opérateurs n'ont pas à traiter de types mixtes (`Polygon | MultiPolygon`).

<a id="geo_bbox"></a>`spatial.bbox` renvoie le rectangle englobant d'un polygone ou d'un multipolygone sous forme
d'enregistrement (null pour null ; une erreur pour un autre type ou pour un polygone vide). Placez ses champs à côté
de la géométrie (`{...this, ...spatial.bbox(geometry)}`) : un test sur les rectangles englobants se réduit alors à quatre
comparaisons, qu'une `join` peut exploiter avant le test exact.

Pour un fichier entier de polygones, l'opérateur [spatial.polygons](../operators/geo_utilities.md#geo_polygons) applique
les deux fonctions et ajoute un `fid` unique.

Différence avec PostGIS : le rectangle englobant est un enregistrement en degrés, et non une valeur de type `box2d`.

## Exemples {#examples}

---

Les deux fonctions employées comme fonctions scalaires, en SQL :

```mdtest-input polys.json
{"code":"W","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"code":"E","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.8]]]]}}
```

```mdtest-command dir=lib
super -s -c "import spatial
  SELECT code, spatial.to_multipolygon(geometry).type AS type, spatial.bbox(geometry).xmax AS xmax
  FROM '$HOME/polys.json' ORDER BY code"
```
```mdtest-output
{code:"E",type:"MultiPolygon",xmax:-71.1}
{code:"W",type:"MultiPolygon",xmax:-71.2}
```

---

L'emprise d'une couche, calculée à partir des rectangles englobants au moyen des fonctions d'agrégation de SuperSQL :

```mdtest-command dir=lib
super -s -c "import spatial
  values spatial.bbox(geometry)
  | aggregate xmin:=min(xmin), ymin:=min(ymin), xmax:=max(xmax), ymax:=max(ymax)" ~/polys.json
```
```mdtest-output
{xmin:-71.3,ymin:46.8,xmax:-71.1,ymax:46.9}
```

L'emprise obtenue est exacte : c'est le minimum des minimums et le maximum des maximums. Comme tous les rectangles
englobants de la bibliothèque, elle repose sur le minimum et le maximum des longitudes. Un polygone qui traverse
l'antiméridien (de 179,9° à -179,9°) reçoit donc un rectangle englobant de -179,9 à 179,9, qui couvre presque le
monde entier.

## Voir aussi {#see-also}

- [spatial.polygons, spatial.box_cells, spatial.point_cells](../operators/geo_utilities.md), [spatial.xmin, spatial.envelope](st_bbox.md), [spatial.multi](st_constructors.md#spatialmulti)
