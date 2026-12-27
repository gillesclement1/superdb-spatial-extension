# geo_area {#geo_area}

*Opérateur*

superficie géodésique de polygones, en mètres carrés

## Synopsis {#synopsis}

```
geo_area
```
```
entrée: {pid: any, geometry: Polygon | MultiPolygon}
sortie: {pid: any, a: float64}
```

Bibliothèque : `geo.spq` (avec `geo-types.spq`).  Équivalent dans PostGIS : `ST_Area(geog geography)`.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | mètres carrés, sur l'ellipsoïde WGS 84 ; coordonnées projetées : unités carrées de la projection, dans le plan |
| Cas limites | des lignes qui partagent un `pid` : une ligne, la somme ; une géométrie null ou vide : aucune ligne ; une géométrie non valide, ou d'un autre genre : la ligne, avec l'erreur dans `a` |
| Limites | la validité n'est pas vérifiée : un polygone qui s'auto-intersecte peut donner une superficie fausse sans erreur |
| Voir aussi | [st_area](../functions/st_measures.md#st_area) pour une seule géométrie, [geo_intersection_area](geo_intersection_area.md) pour la superficie commune à deux couches |

## Description {#description}

L'opérateur `geo_area` calcule la superficie de chaque polygone sur l'ellipsoïde
WGS 84, en mètres carrés.  Son entrée est un flux de lignes portant une clé `pid`
et une `geometry` (`Polygon` ou `MultiPolygon`, GeoJSON ou typée).  Il produit une ligne
`{pid, a}` par `pid` : les lignes qui partagent un `pid` donnent une seule ligne, la somme de leurs superficies.

Comme dans PostGIS, la superficie est celle de la surface délimitée par les anneaux extérieurs,
moins celle des trous, mesurée sur l'ellipsoïde plutôt que dans le plan des
coordonnées.  La valeur concorde avec `ST_Area` d'une `geography` avec la valeur
par défaut `use_spheroid = true`.  Une géométrie dont une coordonnée dépasse 360 en valeur absolue (des coordonnées
projetées, par exemple les mètres d'EPSG:32198) est mesurée dans le plan, dans les unités de ses coordonnées, comme
`st_area` et PostGIS sur `geometry` (voir [Mesures](../functions/st_measures.md)).

Différences avec PostGIS :
- `geo_area` est un opérateur sur un flux de lignes, pas une fonction d'une valeur.
  Pour garder les autres champs d'une ligne, joignez la sortie à l'entrée sur `pid` (voir les
  exemples).
- Le sens de parcours des anneaux n'importe pas : le premier anneau de chaque
  polygone compte positivement, les autres négativement.
- Chaque arête, prise comme une géodésique (alors que [geo_locate](geo_locate.md) et les prédicats la prennent droite en
  longitude et latitude), apporte son trapèze géodésique à la superficie (le S12 de Karney),
  calculé en SuperSQL.  Les arêtes de 0,01° ou plus emploient la formule inverse
  de Vincenty pour les azimuts ; les arêtes plus courtes, une sphère authalique (de même
  superficie).  Sur des couches de polygones réels, les résultats concordent avec une implémentation native fondée sur
  GeographicLib à 1e-7 près en valeur relative.
- Une géométrie null ou vide ne donne aucune ligne de sortie (PostGIS renvoie 0 ou null).  Une valeur qui n'est pas une
  géométrie valide donne la ligne `{pid, a}` avec l'erreur de `geo_typed`, `{message, on}`, dans `a`, et un autre genre
  (une LineString…) l'erreur « geo_area: a Polygon or a MultiPolygon is expected » (2.0 ; la 1.x écartait la ligne).

## Exemples {#examples}

---

Le fichier d'entrée contient un carré de 0,1° sur 0,1° à la latitude 46,8°, et le même
carré avec un trou :

```mdtest-input polys.json
{"pid":1,"name":"square","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"pid":2,"name":"square with a hole","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]}}
```

Syntaxe pipeline :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "geo_area | values {pid, km2:a / 1e6}" ~/polys.json
```
```mdtest-output
{pid:1,km2:84.78617970122528}
{pid:2,km2:71.22038773715973}
```

Les deux lignes diffèrent de 13,57 km², la superficie du seul trou de 0,04° : le trou est soustrait de l'anneau extérieur.
Les anneaux ne sont pas vérifiés : un « trou » tracé hors de son anneau extérieur est soustrait tout de même ; validez donc
d'abord les polygones ([geo_validate](geo_validate.md)).

---

En SQL, avec l'opérateur dans une sous-requête :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "
  SELECT pid, round(a / 10000.0) AS hectares
  FROM (FROM '$HOME/polys.json' | geo_area)
  ORDER BY pid"
```
```mdtest-output
{pid:1,hectares:8479.}
{pid:2,hectares:7122.}
```

---

La sortie jointe à son entrée, pour garder les autres champs (`-static`
permet au SQL de résoudre les colonnes d'un fichier JSON) :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -static -s -c "
  SELECT p.name AS name, round(q.a / 10000.0) AS hectares
  FROM '$HOME/polys.json' AS p
  JOIN (FROM '$HOME/polys.json' | geo_area) AS q ON p.pid = q.pid
  ORDER BY name"
```
```mdtest-output
{name:"square",hectares:8479.}
{name:"square with a hole",hectares:7122.}
```

La jointure n'est biunivoque que si `pid` est unique : `geo_area` donne une ligne par `pid` ; deux lignes d'entrée de même
`pid` sortent donc en une seule ligne, qui porte la somme de leurs superficies.  Une ligne dont la géométrie est null ou
vide n'a pas de ligne de superficie et disparaît de ce `JOIN` ; un `LEFT JOIN` la garde, avec un null.

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

---

**Quels lacs sont les plus grands?**  Trois lacs au nord de Québec, tracés en polygones grossiers, classés par superficie
en hectares :

```mdtest-input lacs.json
{"pid":"Lac Saint-Charles","geometry":{"type":"Polygon","coordinates":[[[-71.39,46.90],[-71.37,46.90],[-71.36,46.93],[-71.38,46.94],[-71.39,46.90]]]}}
{"pid":"Lac Beauport","geometry":{"type":"Polygon","coordinates":[[[-71.30,46.96],[-71.29,46.96],[-71.29,46.97],[-71.30,46.97],[-71.30,46.96]]]}}
{"pid":"Lac Delage","geometry":{"type":"Polygon","coordinates":[[[-71.40,46.955],[-71.395,46.955],[-71.395,46.96],[-71.40,46.96],[-71.40,46.955]]]}}
```
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "from '$HOME/lacs.json' | geo_area | values {lake:pid, ha:round(a / 1e4)} | sort -r ha"
```
```mdtest-output
{lake:"Lac Saint-Charles",ha:635.}
{lake:"Lac Beauport",ha:85.}
{lake:"Lac Delage",ha:21.}
```

---

**La densité de population des municipalités.**  Joignez la superficie à la population, par `pid`, puis divisez :

```mdtest-input municipalites.json
{"pid":"Lac-Beauport","pop":8000,"geometry":{"type":"Polygon","coordinates":[[[-71.35,46.93],[-71.22,46.93],[-71.22,47.03],[-71.35,47.03],[-71.35,46.93]]]}}
{"pid":"Stoneham-et-Tewkesbury","pop":9000,"geometry":{"type":"Polygon","coordinates":[[[-71.5,46.98],[-71.25,46.98],[-71.25,47.3],[-71.5,47.3],[-71.5,46.98]]]}}
```
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -static -s -c "
  SELECT m.pid AS municipality, round(q.a / 1e6) AS km2, round(m.pop / (q.a / 1e6)) AS per_km2
  FROM '$HOME/municipalites.json' AS m
  JOIN (FROM '$HOME/municipalites.json' | geo_area) AS q ON m.pid = q.pid
  ORDER BY per_km2 DESC"
```
```mdtest-output
{municipality:"Lac-Beauport",km2:110.,per_km2:73.}
{municipality:"Stoneham-et-Tewkesbury",km2:675.,per_km2:13.}
```

Les populations et les formes sont inventées pour l'exemple ; avec les vraies limites, la même requête donne la densité de
chaque municipalité.

---

**La superficie totale d'une couche.**  Les lignes qui partagent un `pid` s'additionnent : donnez le même `pid` à chaque lac
pour obtenir la superficie en eau sur une seule ligne (il en va de même pour les nombreuses parties de la zone agricole
d'une municipalité).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "from '$HOME/lacs.json' | values {pid:'all lakes', geometry} | geo_area | values {pid, ha:round(a / 1e4)}"
```
```mdtest-output
{pid:"all lakes",ha:741.}
```

---

**Mesurer sur l'ellipsoïde, pas sur une carte.**  Le Nord-du-Québec, tiré de l'extrait de `data/` enregistré dans la
conique conforme de Lambert du Québec, donné une fois en longitude et latitude et une fois tel qu'il est enregistré :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  from '../../../../data/sda/regions.jsonl'
  | where st_contains(st_transform(geometry, 32198, 4326), st_point(-75.0, 52.0))
  | values {pid:'lon, lat', geometry:st_transform(geometry, 32198, 4326)}, {pid:'Lambert', geometry}
  | geo_area | values {pid, km2:round(a / 1e6)}"
```
```mdtest-output
{pid:"Lambert",km2:852080.}
{pid:"lon, lat",km2:860017.}
```

La première est la superficie sur l'ellipsoïde WGS 84 ; la seconde, la superficie planaire de la carte, 0,9 % plus petite,
car `geo_area` mesure des coordonnées projetées dans leurs propres unités.  Web Mercator donnerait 2 776 958 km² : voir la
carte de [Coordonnées et systèmes de référence](../../geospatial/coordinates.md).

## Voir aussi {#see-also}

- PostGIS [ST_Area](https://postgis.net/docs/ST_Area.html)
- C. F. F. Karney, *Algorithms for geodesics*, J. Geodesy 87 (2013)
