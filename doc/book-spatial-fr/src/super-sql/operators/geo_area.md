# geo_area {#geo_area}

*Opérateur*

Calcule la superficie géodésique de polygones, en mètres carrés

## Synopsis {#synopsis}

```
geo_area
```
```
entrée: {pid: any, geometry: Polygon | MultiPolygon}
sortie: {pid: any, a: float64}
```

Bibliothèque : `geo.spq` (avec `geo-types.spq`). Équivalent PostGIS : `ST_Area(geog geography)`.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | mètres carrés, sur l'ellipsoïde WGS 84 ; coordonnées projetées : unités carrées de la projection, dans le plan |
| Cas limites | plusieurs lignes de même `pid` : une seule ligne, qui porte la somme ; une géométrie null ou vide : aucune ligne ; une géométrie non valide ou d'un autre type géométrique : la ligne, avec l'erreur dans `a` |
| Limites | aucune vérification de validité : un polygone qui s'auto-intersecte peut produire, sans erreur, une superficie erronée |
| Voir aussi | [st_area](../functions/st_measures.md#st_area) pour une seule géométrie, [geo_intersection_area](geo_intersection_area.md) pour la superficie commune à deux couches |

## Description {#description}

L'opérateur `geo_area` calcule la superficie de chaque polygone sur l'ellipsoïde WGS 84, en mètres carrés. Il lit un
flux de lignes qui portent une clé `pid` et une `geometry` (`Polygon` ou `MultiPolygon`, sous forme GeoJSON ou typée).
Il produit une ligne `{pid, a}` par `pid` : les lignes de même `pid` sont regroupées en une seule, qui porte la somme
de leurs superficies.

Comme PostGIS, l'opérateur mesure la surface délimitée par les anneaux extérieurs, diminuée de celle des trous, sur
l'ellipsoïde plutôt que dans le plan des coordonnées. La valeur concorde avec `ST_Area` appliquée à une `geography`
avec l'option par défaut `use_spheroid = true`. Une géométrie dont une coordonnée dépasse 360 en valeur absolue est
exprimée en coordonnées projetées, par exemple en mètres d'EPSG:32198. L'opérateur la mesure alors dans le plan, dans
l'unité de ses coordonnées, comme `st_area` et comme PostGIS avec le type `geometry` (voir
[Mesures](../functions/st_measures.md)).

Différences avec PostGIS :
- `geo_area` est un opérateur de flux qui traite des lignes, et non une fonction appliquée à une valeur. Pour
  conserver les autres champs d'une ligne, joignez la sortie à l'entrée sur `pid` (voir les exemples).
- Le sens de parcours des anneaux est indifférent : le premier anneau de chaque polygone est compté positivement, les
  autres négativement.
- L'opérateur traite chaque arête comme une géodésique, alors que [geo_locate](geo_locate.md) et les prédicats spatiaux
  la considèrent comme un segment de droite en longitude et latitude. Chaque arête contribue à la superficie par son
  trapèze géodésique (le S12 de Karney), calculé en SuperSQL. Pour les azimuts, les arêtes de 0,01° ou plus emploient la
  formule inverse de Vincenty, et les arêtes plus courtes, une sphère authalique (de même superficie que l'ellipsoïde).
  Sur des couches de polygones réels, les résultats concordent à 1e-7 près, en valeur relative, avec une implémentation
  native fondée sur GeographicLib.
- Une géométrie null ou vide ne produit aucune ligne, alors que PostGIS renvoie 0 ou null. Une valeur qui n'est pas
  une géométrie valide produit la ligne `{pid, a}`, avec dans `a` l'erreur de `geo_typed`, `{message, on}`. Une
  géométrie d'un autre type (une LineString, par exemple) produit l'erreur « geo_area : a Polygon or a MultiPolygon
  is expected » (depuis la version 2.0 ; la version 1.x écartait la ligne).

## Exemples {#examples}

---

Le fichier d'entrée contient un carré de 0,1° de côté à la latitude 46,8°, puis le même carré percé d'un trou :

```mdtest-input polys.json
{"pid":1,"name":"square","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"pid":2,"name":"square with a hole","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]}}
```

Syntaxe de pipeline :

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "geo_area | values {pid, km2:a / 1e6}" ~/polys.json
```
```mdtest-output
{pid:1,km2:84.78617970122528}
{pid:2,km2:71.22038773715973}
```

Les deux superficies diffèrent de 13,57 km², soit la superficie du trou de 0,04° : l'opérateur soustrait le trou de
l'anneau extérieur. Il ne vérifie pas les anneaux : il soustrait même un « trou » situé hors de son anneau extérieur.
Il convient donc de valider d'abord les polygones ([geo_validate](geo_validate.md)).

---

En SQL, placez l'opérateur dans une sous-requête :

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

Pour conserver les autres champs, joignez la sortie à son entrée (`-static` permet au SQL de résoudre les colonnes
d'un fichier JSON) :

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

La jointure n'associe chaque ligne à une seule autre que si `pid` est unique. En effet, `geo_area` produit une ligne
par `pid` : deux lignes d'entrée de même `pid` en produisent une seule, qui porte la somme de leurs superficies. Une
ligne dont la géométrie est null ou vide n'a pas de superficie, et ce `JOIN` l'écarte ; un `LEFT JOIN` la conserve,
avec une valeur null.

## Usages courants {#common-uses}

*Performances à grande échelle : [Mesures](../../benchmarks.md#measures) dans les Bancs d'essai.*

---

**Quels lacs sont les plus grands ?** Cet exemple classe par superficie, en hectares, trois lacs situés au nord de
Québec, tracés à main levée :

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

**Densité de population des municipalités.** La superficie est jointe à la population sur `pid`, puis la population
est divisée par la superficie :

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

Les populations et les formes sont fictives. Avec les limites municipales réelles, la même requête produit la densité
de chaque municipalité.

---

**Superficie totale d'une couche.** Les superficies des lignes de même `pid` s'additionnent. Il suffit donc
d'attribuer le même `pid` à tous les lacs pour obtenir la superficie en eau sur une seule ligne. Le procédé s'applique
aussi aux nombreuses parcelles de la zone agricole d'une municipalité.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "from '$HOME/lacs.json' | values {pid:'all lakes', geometry} | geo_area | values {pid, ha:round(a / 1e4)}"
```
```mdtest-output
{pid:"all lakes",ha:741.}
```

---

**Mesurer sur l'ellipsoïde, et non sur une carte.** L'extrait du répertoire `data/` contient le Nord-du-Québec,
enregistré dans la projection conique conforme de Lambert du Québec. La requête le mesure une fois converti en
longitude et latitude, puis tel qu'il est enregistré :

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

La ligne `lon, lat` donne la superficie sur l'ellipsoïde WGS 84 ; la ligne `Lambert`, la superficie planaire sur la
carte, inférieure de 0,9 %, car `geo_area` mesure des coordonnées projetées dans leur propre unité. En Web Mercator,
la superficie serait de 2 776 958 km² : voir la carte de
[Coordonnées et systèmes de référence](../../geospatial/coordinates.md).

## Voir aussi {#see-also}

- PostGIS [ST_Area](https://postgis.net/docs/ST_Area.html)
- C. F. F. Karney, *Algorithms for geodesics*, J. Geodesy 87 (2013)
