# Distances geo_* {#geo_-distance}

*Opérateurs*

Mesure la distance entre les points d'une couche et les polygones d'une autre couche, sur l'ellipsoïde WGS 84

## Synopsis {#synopsis}

```
spatial.edge_rows
spatial.near_boxes
spatial.point_distance
```
```
spatial.edge_rows       entrée: {fid, geometry: MultiPolygon, ymin, ymax}     (spatial.polygons)
                    sortie: {fid, cy, x1, y1, x2, y2}
spatial.near_boxes      entrée: {pid, lon, lat, fid, xmin, ymin, xmax, ymax}   (un point contre chaque boîte)
                    sortie: les lignes dont le polygone peut être le plus proche
spatial.point_distance  entrée: {pid, fid, lon, lat, cy, x1, y1, x2, y2}       (un point contre chaque arête)
                    sortie: {pid, fid, d: float64}
```

Bibliothèque : `geo.spq` (avec `geo-types.spq`). Équivalent PostGIS : `ST_Distance(geog, geog)`, appliqué à des couches
entières.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `d` en mètres : longueur de la géodésique jusqu'au point le plus proche des arêtes, déterminé dans un plan local ; 0 à l'intérieur ; coordonnées projetées : distance planaire, dans l'unité de la projection |
| Hypothèse sur les coordonnées | chaque arête est un segment rectiligne en longitude et en latitude |
| Cas limites | point à l'intérieur d'un polygone : 0 (règle pair-impair) |
| Limites | le passage par un plan local peut retenir un point légèrement plus éloigné que le point le plus proche : écart d'au plus 1,3 m en deçà de 7 km et de 29 m en deçà de 130 km, mesuré sur les polygones municipaux du Québec |
| Voir aussi | [spatial.distance](../functions/st_measures.md#spatialdistance), plus exacte, pour un seul point et un seul polygone |

## Description {#description}

<a id="geo_point_distance"></a>La distance entre chaque point d'une couche et les polygones d'une autre couche se
calcule en trois étapes, chacune assurée par un opérateur qui traite des lignes :
- `spatial.edge_rows` produit une ligne par arête de chaque polygone, avec `cy`, la latitude du centre de son rectangle
  englobant ;
- `spatial.near_boxes` conserve, pour chaque point, les polygones susceptibles d'être les plus proches, d'après leurs seuls
  rectangles englobants. Un polygone touche chacun des côtés de son rectangle englobant : sa distance au point n'excède
  donc pas celle de la plus proche des extrémités éloignées des quatre côtés (borne supérieure) et n'est pas inférieure
  à la distance au rectangle lui-même (borne inférieure). L'opérateur écarte un polygone dont la borne inférieure
  dépasse le double de la plus petite borne supérieure parmi les polygones candidats du point. Le facteur 2 absorbe
  l'écart entre la mesure plane employée à cette étape (longitudes multipliées par le cosinus de la latitude) et la
  géodésique ;
- `spatial.point_distance` confronte chaque point à chaque arête d'un polygone, détermine dans un plan local le point le
  plus proche des arêtes, puis mesure la géodésique jusqu'à ce point avec la fonction
  [spatial.geodesic](../functions/geo_geodesy.md#geo_geodesic). Un point situé à l'intérieur du polygone reçoit une distance
  nulle (règle pair-impair).

Les coordonnées sont considérées comme projetées lorsqu'une coordonnée du point ou du polygone dépasse 360 en valeur
absolue (voir [Mesures](../functions/st_measures.md)). `spatial.near_boxes` et `spatial.point_distance` n'appliquent alors
aucun facteur d'échelle au plan : la distance est planaire et s'exprime dans l'unité des coordonnées, comme avec le type
`geometry` de PostGIS.

Pour un seul point et un seul polygone, [spatial.distance](../functions/st_measures.md#spatialdistance) renvoie la distance
sous forme de valeur scalaire, avec une meilleure exactitude. Elle recherche le point le plus proche sur
l'ellipsoïde, alors que `spatial.point_distance` passe par un plan local, qui peut retenir un point légèrement plus
éloigné. Pour 5 000 points et les polygones municipaux du Québec, nous avons comparé les résultats au minimum
géodésique calculé par recherche exhaustive. `spatial.point_distance` l'a dépassé d'au plus 1,3 m pour les points situés à
moins de 7 km, de 29 m à moins de 130 km et de 2,2 km (0,17 %) jusqu'à 2 100 km ; `spatial.distance`, de moins de 0,01 mm.

Différences avec PostGIS :
- une arête est le segment rectiligne en longitude et en latitude, alors que le type `geography` de PostGIS lui fait
  suivre la géodésique. Les distances concordent à 0,03 % près sur des arêtes ordinaires, et à 0,8 % près sur des arêtes
  de plusieurs dizaines de kilomètres dans le Nord.

## Exemples {#examples}

---

Recherchons le polygone le plus proche de chaque point, ainsi que sa distance, pour deux points et deux carrés (une
jointure SQL forme les paires, puis les opérateurs s'appliquent) :

```mdtest-input polys.json
{"code":"W","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"code":"E","geometry":{"type":"Polygon","coordinates":[[[-71.0,46.8],[-70.9,46.8],[-70.9,46.9],[-71.0,46.9],[-71.0,46.8]]]}}
```
```mdtest-input pts.json
{"pid":1,"lon":-71.15,"lat":46.85}
{"pid":2,"lon":-71.25,"lat":46.85}
```

```mdtest-command dir=lib
super -o ~/p.bsup -c "import spatial spatial.polygons" ~/polys.json
super -o ~/e.bsup -c "import spatial spatial.edge_rows" ~/p.bsup
super -s -c "import spatial
  from '$HOME/pts.json'
  | join (from '$HOME/p.bsup' | values {fid, xmin, ymin, xmax, ymax}) as {P, B} on true
  | values {...P, ...B}
  | spatial.near_boxes
  | join (from '$HOME/e.bsup') as {N, E} on N.fid = E.fid
  | values {pid:N.pid, fid:N.fid, lon:N.lon, lat:N.lat, cy:E.cy, x1:E.x1, y1:E.y1, x2:E.x2, y2:E.y2}
  | spatial.point_distance
  | sort pid, d
  | values {pid, fid, d:round(d)}"
```
```mdtest-output
{pid:1,fid:1,d:3813.}
{pid:1,fid:2,d:11440.}
{pid:2,fid:1,d:0.}
```

Le point 1 se trouve entre les carrés, plus près de celui de l'ouest ; `spatial.near_boxes` conserve les deux, car la
borne inférieure du carré de l'est reste en deçà du double de la plus petite borne supérieure. Le point 2 se trouve à
l'intérieur du carré de l'ouest.

`spatial.point_distance` produit une ligne pour chaque polygone retenu par `spatial.near_boxes`, et non pour le seul plus
proche : conservez la première ligne de chaque `pid` après le tri, ou calculez `min(d)` par `pid`. Les 3 813 m du
point 1 correspondent à la géodésique jusqu'au côté situé à -71,2°, le long du parallèle du point, telle que la calcule
`geod` (3 813,4 m).

## Usages courants {#common-uses}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

Considérons cinq aires protégées au nord de Québec, représentées approximativement par des rectangles, et quatre
écoles :

```mdtest-input aires.json
{"fid":1,"name":"Parc national de la Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.55,47.05],[-71.1,47.05],[-71.1,47.25],[-71.55,47.25],[-71.55,47.05]]]]}}
{"fid":2,"name":"Mont-Sainte-Anne","geometry":{"type":"MultiPolygon","coordinates":[[[[-70.95,47.05],[-70.85,47.05],[-70.85,47.12],[-70.95,47.12],[-70.95,47.05]]]]}}
{"fid":3,"name":"Station touristique Duchesnay","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.68,46.86],[-71.58,46.86],[-71.58,46.89],[-71.68,46.89],[-71.68,46.86]]]]}}
{"fid":4,"name":"Parc de la Chute-Montmorency","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.16,46.88],[-71.14,46.88],[-71.14,46.895],[-71.16,46.895],[-71.16,46.88]]]]}}
{"fid":5,"name":"Parc de la Plage-Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.45,46.82],[-71.4,46.82],[-71.4,46.85],[-71.45,46.85],[-71.45,46.82]]]]}}
```
```mdtest-input ecoles.json
{"pid":1,"lon":-71.4,"lat":46.95}
{"pid":2,"lon":-71.47,"lat":46.93}
{"pid":3,"lon":-70.95,"lat":47.03}
{"pid":4,"lon":-71.22,"lat":46.81}
```

---

**À quelle distance chaque école se trouve-t-elle de l'aire protégée la plus proche ?** Produisons les lignes de
`spatial.point_distance`, puis conservons la plus petite distance par école :

```mdtest-command dir=lib
super -o ~/ap.bsup -c "import spatial values {code:name, geometry} | spatial.polygons" ~/aires.json
super -o ~/ae.bsup -c "import spatial spatial.edge_rows" ~/ap.bsup
super -s -c "import spatial
  from '$HOME/ecoles.json'
  | join (from '$HOME/ap.bsup' | values {fid, xmin, ymin, xmax, ymax}) as {P, B} on true
  | values {...P, ...B}
  | spatial.near_boxes
  | join (from '$HOME/ae.bsup') as {N, E} on N.fid = E.fid
  | values {pid:N.pid, fid:N.fid, lon:N.lon, lat:N.lat, cy:E.cy, x1:E.x1, y1:E.y1, x2:E.x2, y2:E.y2}
  | spatial.point_distance
  | aggregate km:=round(min(d) / 100) / 10 by pid | sort pid"
```
```mdtest-output
{pid:1,km:11.1}
{pid:2,km:9.}
{pid:3,km:2.2}
{pid:4,km:9.}
```

Pour sélectionner les points situés « à moins de 100 m d'un plan d'eau », appliquez le même pipeline aux polygones
des lacs, en ajoutant `where d <= 100.0` après `spatial.point_distance`.

---

**Quelle aire est la plus proche, et quel est son nom ?** `spatial.polygons` numérote les polygones dans `fid` et
conserve le nom dans `code` :

```mdtest-command dir=lib
super -s -c "import spatial
  from '$HOME/ecoles.json'
  | join (from '$HOME/ap.bsup' | values {fid, xmin, ymin, xmax, ymax}) as {P, B} on true
  | values {...P, ...B}
  | spatial.near_boxes
  | join (from '$HOME/ae.bsup') as {N, E} on N.fid = E.fid
  | values {pid:N.pid, fid:N.fid, lon:N.lon, lat:N.lat, cy:E.cy, x1:E.x1, y1:E.y1, x2:E.x2, y2:E.y2}
  | spatial.point_distance
  | aggregate best:=min(d) by pid, fid | sort pid, best
  | aggregate f:=collect(fid) by pid
  | join (from '$HOME/ap.bsup') as {S, A} on S.f[0] = A.fid
  | values {school:S.pid, nearest:A.code} | sort school"
```
```mdtest-output
{school:1,nearest:"Parc de la Plage-Jacques-Cartier"}
{school:2,nearest:"Parc de la Plage-Jacques-Cartier"}
{school:3,nearest:"Mont-Sainte-Anne"}
{school:4,nearest:"Parc de la Chute-Montmorency"}
```

## Voir aussi {#see-also}

- [spatial.geodesic, spatial.edge_area](../functions/geo_geodesy.md), [spatial.distance](../functions/st_measures.md#spatialdistance), [spatial.areas](geo_area.md), [spatial.polygons](geo_utilities.md#geo_polygons)
- C. F. F. Karney, *Algorithms for geodesics*, J. Geodesy 87 (2013)
