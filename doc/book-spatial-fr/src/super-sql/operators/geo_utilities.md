# Utilitaires geo_* {#geo_-utilities}

*Opérateurs*

Préparent des fichiers de polygones pour les jointures et associent des points à des rectangles englobants au moyen
d'une grille

## Synopsis {#synopsis}

```
geo_polygons
geo_box_cells <xmin>, <ymin>, <xmax>, <ymax>
geo_point_cells <lon>, <lat>
```
```
geo_polygons     entrée: {...fields, geometry: Polygon | MultiPolygon}
                 sortie: {...fields, geometry: MultiPolygon, fid: int64, xmin, ymin, xmax, ymax}
geo_box_cells    sortie: chaque ligne d'entrée avec geo_cell: int64, une à quatre lignes par boîte
geo_point_cells  sortie: chaque ligne d'entrée avec geo_cell: int64, seize lignes par point
```

Bibliothèque : `geo.spq` (avec `geo-types.spq`). Équivalents PostGIS : `ST_Multi(geom)`, `Box2D(geom)` / `ST_XMin` …,
et l'index GiST pour la jointure par grille.

## Description {#description}

<a id="geo_polygons"></a>`geo_polygons` prépare un fichier de polygones pour les jointures. Il applique à chaque
ligne les fonctions [geo_to_multipolygon et geo_bbox](../functions/geo_geometry.md) : la géométrie devient un
`MultiPolygon`, la ligne reçoit un `fid` unique (son numéro de ligne) et les bornes de son rectangle englobant.

<a id="geo_box_cells"></a>`geo_box_cells` et `geo_point_cells` transforment une jointure « point dans un rectangle
englobant » en jointure par hachage :
- chaque rectangle englobant reçoit le niveau de grille auquel il tient dans une seule cellule (des cellules de 32° au
  niveau 0, dont le côté diminue de moitié à chaque niveau jusqu'au niveau 15, soit environ 0,001°) ; il couvre donc
  de une à quatre cellules ;
- chaque point reçoit sa cellule à chacun des 16 niveaux ;
- un point et un rectangle englobant qui partagent une `geo_cell` forment une paire candidate ; le test d'appartenance
  au rectangle, puis le test exact, déterminent le résultat.

Une paire formée d'un point et d'un rectangle englobant n'est produite qu'une seule fois, puisque le point a une cellule
par niveau et que le rectangle n'occupe qu'un niveau. La grille a son origine en (-80 ; 44), mais elle fonctionne aussi
pour les points et les rectangles situés ailleurs (les indices de cellule deviennent négatifs).
[geo_locate](geo_locate.md) emploie sa propre grille à plusieurs niveaux sur les jeux de données préparés ; ces deux
opérateurs sont destinés au cas où les polygones se trouvent dans un fichier.

Différences avec PostGIS : les rectangles englobants sont des enregistrements en degrés, et non un type `box2d`. La
jointure par grille s'écrit dans la requête, alors que PostGIS emploie son index de façon implicite.

## Exemples {#examples}

---

Normalisons des polygones et calculons leurs rectangles englobants :

```mdtest-input polys.json
{"code":"W","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"code":"E","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.8]]]]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "geo_polygons | values {fid, code, type:geometry.type, xmin, ymin, xmax, ymax} | sort fid" ~/polys.json
```
```mdtest-output
{fid:1,code:"W",type:"MultiPolygon",xmin:-71.3,ymin:46.8,xmax:-71.2,ymax:46.9}
{fid:2,code:"E",type:"MultiPolygon",xmin:-71.2,ymin:46.8,xmax:-71.1,ymax:46.9}
```

Le rectangle englobant de E, un triangle, est celui de ses trois sommets. `fid` suit l'ordre d'arrivée des lignes : un
fichier ordonné autrement produit d'autres numéros. Conservez donc le `fid` avec la sortie plutôt que de le recalculer.

---

Recherchons les points situés dans les rectangles englobants au moyen de la jointure par grille, puis appliquons le
test exact
([st_covers](../functions/st_predicates.md#st_covers)) :

```mdtest-input pts.json
{"pid":1,"lon":-71.25,"lat":46.85}
{"pid":2,"lon":-71.12,"lat":46.85}
{"pid":3,"lon":-71.15,"lat":46.88}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -o ~/p.bsup -c "geo_polygons" ~/polys.json
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/pts.json' | geo_point_cells lon, lat
  | join (from '$HOME/p.bsup' | geo_box_cells xmin, ymin, xmax, ymax) as {P, C} on P.geo_cell = C.geo_cell
  | where P.lon >= C.xmin and P.lon <= C.xmax and P.lat >= C.ymin and P.lat <= C.ymax
  | where st_covers(C.geometry, st_point(P.lon, P.lat))
  | values {pid:P.pid, code:C.code}
  | sort pid"
```
```mdtest-output
{pid:1,code:"W"}
{pid:2,code:"E"}
```

Le point 3 se trouve dans le rectangle englobant du triangle est, mais hors du triangle.

## Voir aussi {#see-also}

- [geo_to_multipolygon, geo_bbox](../functions/geo_geometry.md), [geo_locate](geo_locate.md), [st_xmin, st_envelope](../functions/st_bbox.md), [st_multi](../functions/st_constructors.md#st_multi)
