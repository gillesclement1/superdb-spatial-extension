# Distances geo_* {#geo_-distance}

*Opérateurs*

Mesure la distance des points d'une couche aux polygones d'une autre, sur l'ellipsoïde WGS 84

## Synopsis {#synopsis}

```
geo_edge_rows
geo_near_boxes
geo_point_distance
```
```
geo_edge_rows       entrée: {fid, geometry: MultiPolygon, ymin, ymax}     (geo_polygons)
                    sortie: {fid, cy, x1, y1, x2, y2}
geo_near_boxes      entrée: {pid, lon, lat, fid, xmin, ymin, xmax, ymax}   (un point contre chaque boîte)
                    sortie: les lignes dont le polygone peut être le plus proche
geo_point_distance  entrée: {pid, fid, lon, lat, cy, x1, y1, x2, y2}       (un point contre chaque arête)
                    sortie: {pid, fid, d: float64}
```

Bibliothèque : `geo.spq` (avec `geo-types.spq`). Équivalent PostGIS : `ST_Distance(geog, geog)`, appliqué à des couches
entières.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `d` en mètres : longueur de la géodésique jusqu'au point des arêtes le plus proche, trouvé dans un plan local ; 0 à l'intérieur ; coordonnées projetées : unité de la projection, dans le plan |
| Hypothèse sur les coordonnées | chaque arête est droite en longitude et en latitude |
| Cas limites | point à l'intérieur d'un polygone : 0 (règle pair-impair) |
| Limites | le plan local peut retenir un point un peu trop éloigné : jusqu'à 1,3 m d'écart à moins de 7 km, et 29 m à moins de 130 km, sur les polygones municipaux du Québec |
| Voir aussi | [st_distance](../functions/st_measures.md#st_distance), plus exacte, pour un point et un polygone |

## Description {#description}

<a id="geo_point_distance"></a>Pour mesurer la distance de chaque point d'une couche aux polygones d'une autre, trois
opérateurs travaillent sur des lignes :
- `geo_edge_rows` liste les arêtes de chaque polygone, avec `cy`, la latitude du centre de sa boîte ;
- `geo_near_boxes` garde, pour chaque point, les polygones susceptibles d'être les plus proches, d'après leurs seules
  boîtes. Un polygone touche chaque côté de sa boîte : il n'est donc pas plus loin que la plus proche des extrémités
  éloignées des quatre côtés (borne supérieure), ni plus près que la boîte elle-même (borne inférieure). L'opérateur
  écarte un polygone dont la borne inférieure dépasse le double de la plus petite borne supérieure parmi les polygones
  du point. Le facteur 2 couvre l'écart entre la mesure plane employée ici (longitudes multipliées par le cosinus de la
  latitude) et la géodésique ;
- `geo_point_distance` confronte chaque point à chaque arête d'un polygone, trouve dans un plan local le point des
  arêtes le plus proche, puis mesure la géodésique jusqu'à lui avec la fonction
  [geo_geodesic](../functions/geo_geodesy.md#geo_geodesic). Un point intérieur reçoit 0 (règle pair-impair).

Les coordonnées sont projetées quand une coordonnée du point ou du polygone dépasse 360 en valeur absolue (voir
[Mesures](../functions/st_measures.md)). `geo_near_boxes` et `geo_point_distance` ne mettent alors pas le plan à
l'échelle : la distance est planaire, dans l'unité des coordonnées, comme avec le type `geometry` de PostGIS.

Pour un seul point et un seul polygone, [st_distance](../functions/st_measures.md#st_distance) renvoie la distance
sous forme de scalaire, avec plus d'exactitude. Elle cherche le point le plus proche sur l'ellipsoïde, alors que
`geo_point_distance` passe par un plan local, qui peut retenir un point un peu trop éloigné. Nous avons comparé
5 000 points aux polygones municipaux du Québec avec le minimum géodésique calculé par force brute.
`geo_point_distance` l'a dépassé d'au plus 1,3 m pour les points à moins de 7 km, de 29 m à moins de 130 km, et de
2,2 km (0,17 %) jusqu'à 2 100 km ; `st_distance`, de moins de 0,01 mm.

Différences avec PostGIS :
- une arête est le segment droit en longitude et en latitude, alors que le type `geography` de PostGIS suit la
  géodésique. Les distances concordent à 0,03 % près sur des arêtes ordinaires, et à 0,8 % près sur des arêtes de
  plusieurs dizaines de kilomètres dans le Nord.

## Exemples {#examples}

---

Cherchons le polygone le plus proche de chaque point, et sa distance, pour deux points et deux carrés (du SQL pour
les paires, puis les opérateurs) :

```mdtest-input polys.json
{"code":"W","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"code":"E","geometry":{"type":"Polygon","coordinates":[[[-71.0,46.8],[-70.9,46.8],[-70.9,46.9],[-71.0,46.9],[-71.0,46.8]]]}}
```
```mdtest-input pts.json
{"pid":1,"lon":-71.15,"lat":46.85}
{"pid":2,"lon":-71.25,"lat":46.85}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -o ~/p.bsup -c "geo_polygons" ~/polys.json
super -I geo-types.spq -I geo.spq -o ~/e.bsup -c "geo_edge_rows" ~/p.bsup
super -I geo-types.spq -I geo.spq -s -c "
  from '$HOME/pts.json'
  | join (from '$HOME/p.bsup' | values {fid, xmin, ymin, xmax, ymax}) as {P, B} on true
  | values {...P, ...B}
  | geo_near_boxes
  | join (from '$HOME/e.bsup') as {N, E} on N.fid = E.fid
  | values {pid:N.pid, fid:N.fid, lon:N.lon, lat:N.lat, cy:E.cy, x1:E.x1, y1:E.y1, x2:E.x2, y2:E.y2}
  | geo_point_distance
  | sort pid, d
  | values {pid, fid, d:round(d)}"
```
```mdtest-output
{pid:1,fid:1,d:3813.}
{pid:1,fid:2,d:11440.}
{pid:2,fid:1,d:0.}
```

Le point 1 se trouve entre les carrés, plus près de celui de l'ouest ; `geo_near_boxes` garde les deux, car celui de
l'est reste en deçà du double de la borne. Le point 2 se trouve à l'intérieur du carré de l'ouest.

`geo_point_distance` produit une ligne pour chaque polygone retenu par `geo_near_boxes`, et non pour le seul plus
proche : gardez la première ligne de chaque `pid` après le tri, ou prenez `min(d)` par `pid`. Les 3 813 m du point 1
correspondent à la géodésique jusqu'au côté situé à -71,2°, le long de son parallèle, telle que la donne `geod`
(3 813,4 m).

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

Prenons cinq aires protégées au nord de Québec, tracées grossièrement en rectangles, et quatre écoles :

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
`geo_point_distance`, puis gardons la plus petite par école :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -o ~/ap.bsup -c "values {code:name, geometry} | geo_polygons" ~/aires.json
super -I geo-types.spq -I geo.spq -o ~/ae.bsup -c "geo_edge_rows" ~/ap.bsup
super -I geo-types.spq -I geo.spq -s -c "
  from '$HOME/ecoles.json'
  | join (from '$HOME/ap.bsup' | values {fid, xmin, ymin, xmax, ymax}) as {P, B} on true
  | values {...P, ...B}
  | geo_near_boxes
  | join (from '$HOME/ae.bsup') as {N, E} on N.fid = E.fid
  | values {pid:N.pid, fid:N.fid, lon:N.lon, lat:N.lat, cy:E.cy, x1:E.x1, y1:E.y1, x2:E.x2, y2:E.y2}
  | geo_point_distance
  | aggregate km:=round(min(d) / 100) / 10 by pid | sort pid"
```
```mdtest-output
{pid:1,km:11.1}
{pid:2,km:9.}
{pid:3,km:2.2}
{pid:4,km:9.}
```

Pour trouver ce qui se trouve « à moins de 100 m d'un cours d'eau », appliquez la même chaîne aux polygones des lacs,
avec `where d <= 100.0` après `geo_point_distance`.

---

**Quelle aire est la plus proche, et comment s'appelle-t-elle ?** `geo_polygons` numérote les polygones dans `fid` et
garde le nom dans `code` :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "
  from '$HOME/ecoles.json'
  | join (from '$HOME/ap.bsup' | values {fid, xmin, ymin, xmax, ymax}) as {P, B} on true
  | values {...P, ...B}
  | geo_near_boxes
  | join (from '$HOME/ae.bsup') as {N, E} on N.fid = E.fid
  | values {pid:N.pid, fid:N.fid, lon:N.lon, lat:N.lat, cy:E.cy, x1:E.x1, y1:E.y1, x2:E.x2, y2:E.y2}
  | geo_point_distance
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

- [geo_geodesic, geo_edge_area](../functions/geo_geodesy.md), [st_distance](../functions/st_measures.md#st_distance), [geo_area](geo_area.md), [geo_polygons](geo_utilities.md#geo_polygons)
- C. F. F. Karney, *Algorithms for geodesics*, J. Geodesy 87 (2013)
