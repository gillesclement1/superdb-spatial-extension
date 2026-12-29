# spatial.locate {#spatiallocate}

*Opérateur*

Détermine, pour chaque point, les polygones d'une couche qui le contiennent

## Synopsis {#synopsis}

```
spatial.prepare_locate
spatial.locate <layer>
```
```
spatial.prepare_locate  entrée:  {layer: string, fid: int64, geometry: MultiPolygon}
                    charge:  tables geo_bands, geo_boxes
spatial.locate          entrée:  {pid: any, lon: float64, lat: float64}
                    sortie:  {pid: any, fid: int64, loc: int64}
```

Bibliothèque : `geo-rel.spq`. Équivalents PostGIS : `ST_Intersects(point, polygon)`,
`ST_Contains(polygon, point)`, `ST_Covers(polygon, point)`.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | aucune : `loc` vaut 1 à l'intérieur, 2 sur la frontière |
| Hypothèse sur les coordonnées | longitude et latitude, arrondies à 1e-7 degré (environ 1 cm) ; arêtes droites en longitude et en latitude. Transformez d'abord une couche projetée avec [spatial.transform](../functions/st_transform.md) |
| Cas limites | point hors de tout polygone : aucune ligne ; point sur une frontière commune à deux polygones : une ligne pour chacun |
| Limites | s'exécute sous `super db`, sur une couche préparée une fois pour toutes ; les polygones doivent être valides |
| Voir aussi | [spatial.contains, spatial.covers](../functions/st_predicates.md) pour un seul point, [Joindre sur un prédicat spatial](../../joins.md), [Rectangles englobants, index et jointures spatiales](../../geospatial/boxes.md) |

## Description {#description}

Pour chaque point `{pid, lon, lat}`, l'opérateur `spatial.locate` détermine les polygones de la couche `<layer>` qui le
contiennent. Il produit une ligne `{pid, fid, loc}` pour chaque polygone `fid` qui contient le point `pid` :
- `loc` vaut 1 quand le point est à l'intérieur du polygone ;
- `loc` vaut 2 quand il est sur la frontière.

Un point situé hors de tous les polygones ne produit aucune ligne. Un point situé sur une frontière commune à deux
polygones produit une ligne pour chacun.

Dans le vocabulaire de PostGIS, `loc` 1 ou 2 correspond à `ST_Intersects` (et à `ST_Covers`), et `loc` 1 seul à
`ST_Contains`, qui est faux pour un point situé sur la frontière. PostGIS sélectionne les polygones candidats au moyen
d'un index GiST sur leurs rectangles englobants, puis teste chacun d'eux. `spatial.locate` procède de même, avec des
jointures :
- chaque point est mis en relation avec les rectangles englobants des polygones proches, dans une grille à plusieurs
  niveaux ;
- l'opérateur teste ensuite le point contre les arêtes de ces polygones qui croisent sa latitude ; une jointure sur des
  bandes horizontales permet de sélectionner ces arêtes.

Préparez d'abord les polygones, une seule fois, avec `spatial.prepare_locate`. Cet opérateur charge les tables `geo_bands`
et `geo_boxes` de la base de données courante, que toutes les couches partagent (chaque ligne comporte un champ
`layer`). Pour limiter l'occupation mémoire, vous pouvez préparer une couche en plusieurs requêtes, par plages de `fid`.

Différences avec PostGIS :
- le test est exact : l'opérateur arrondit les coordonnées à 1e-7 degré (environ 1 cm), puis dénombre les croisements
  sur des entiers `int64`. Un point situé exactement sur une arête est donc toujours détecté sur la frontière, ce que la
  virgule flottante ne peut garantir ;
- le test est planaire en longitude et en latitude, comme avec le type `geometry` de PostGIS (et non `geography`) : une
  arête est le segment rectiligne qui relie ses extrémités, en degrés. `spatial.prepare_locate` refuse un polygone en
  coordonnées projetées, avec une erreur qui le nomme (voir [spatial.prepare](geo_prepare.md)). Un point en coordonnées
  projetées se trouve hors de tous les polygones et ne produit aucune ligne ;
- les polygones doivent être valides (anneaux fermés, sans auto-intersection).

## Exemples {#examples}

---

Prenons deux carrés adjacents qui partagent le méridien -71,2, et quatre points : un dans le carré ouest, un sur le
côté commun, un hors des deux carrés et un dans le carré est.

```mdtest-input regions.json
{"fid":1,"name":"West","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"name":"East","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]]}}
```
```mdtest-input pts.json
{"pid":1,"lon":-71.25,"lat":46.85}
{"pid":2,"lon":-71.2,"lat":46.85}
{"pid":3,"lon":-71.15,"lat":46.95}
{"pid":4,"lon":-71.12,"lat":46.81}
```

Créez une base de données, chargez les couches, puis préparez les polygones comme couche `regions` :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_bands" "fid geo_boxes" "fid regions" "pid pts"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use regions ~/regions.json
super db -attach ~/lake load -q -use pts ~/pts.json
super db -attach ~/lake -o /dev/null -c "import spatial from regions | values {layer:'regions', fid, geometry} | spatial.prepare_locate"
super db -attach ~/lake -s -c "from geo_boxes"
```
```mdtest-output
{layer:"regions",fid:1,x0:-713000000,y0:468000000,x1:-712000000,y1:469000000}
{layer:"regions",fid:2,x0:-712000000,y0:468000000,x1:-711000000,y1:469000000}
```

Les rectangles englobants s'expriment en unités de 1e-7 degré (-713000000 correspond à -71,3°), et les deux rectangles
partagent le côté x = -712000000. Un rectangle englobant sert uniquement à sélectionner les polygones candidats : un
point situé dans un rectangle peut néanmoins se trouver hors de son polygone. Le test exact de `spatial.locate` permet de
trancher.

---

En syntaxe de pipeline, on constate que le point 2 se trouve sur la frontière des deux carrés, et que le point 3 n'est
dans aucun :

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial from pts | spatial.locate 'regions' | sort pid, fid"
```
```mdtest-output
{pid:1,fid:1,loc:1}
{pid:2,fid:1,loc:2}
{pid:2,fid:2,loc:2}
{pid:4,fid:2,loc:1}
```

L'opérateur arrondit d'abord les coordonnées au 1e-7 degré le plus proche : un point situé à moins de 5e-8 degré
d'un côté (quelques millimètres) se trouve donc sur ce côté. À la longitude -71,20000004, un point obtient `loc` 2
dans les deux carrés ; à -71,20000006, il obtient `loc` 1 dans West.

---

En SQL, recherchons le nom de la région de chaque point, en ne conservant que l'intérieur (comme `ST_Contains`) :

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  SELECT p.pid AS pid, m.name AS name
  FROM (FROM pts | spatial.locate 'regions') AS p
  JOIN regions AS m ON p.fid = m.fid
  WHERE p.loc = 1
  ORDER BY pid"
```
```mdtest-output
{pid:1,name:"West"}
{pid:4,name:"East"}
```

Le point 2 est exclu, car il se trouve sur la frontière des deux carrés : `ST_Contains` l'écarterait aussi. Avec
`p.loc <= 2` (`ST_Intersects`), il apparaîtrait deux fois, une fois pour chaque carré.

## Usages courants {#common-uses}

*Performances à grande échelle : [Jointures et relations](../../benchmarks.md#joins-and-relations) dans les Bancs
d'essai.*

---

**Dans quelle MRC se trouve chaque école ?** Prenons deux municipalités régionales de comté (MRC) au nord de Québec,
représentées approximativement par des rectangles, et quatre écoles définies par leurs coordonnées :

```mdtest-input mrc.json
{"fid":10,"name":"La Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.6,46.85],[-71.25,46.85],[-71.25,47.3],[-71.6,47.3],[-71.6,46.85]]]]}}
{"fid":11,"name":"La Côte-de-Beaupré","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.9],[-70.6,46.9],[-70.6,47.4],[-71.25,47.4],[-71.25,46.9]]]]}}
```
```mdtest-input ecoles.json
{"pid":1,"level":"primary","lon":-71.4,"lat":46.95}
{"pid":2,"level":"secondary","lon":-71.47,"lat":46.93}
{"pid":3,"level":"primary","lon":-70.95,"lat":47.03}
{"pid":4,"level":"primary","lon":-71.22,"lat":46.81}
```
```mdtest-command dir=lib
for t in "fid mrc" "pid ecoles"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use mrc ~/mrc.json
super db -attach ~/lake load -q -use ecoles ~/ecoles.json
super db -attach ~/lake -o /dev/null -c "import spatial from mrc | values {layer:'mrc', fid, geometry} | spatial.prepare_locate"
super db -attach ~/lake -s -c "import spatial
  SELECT e.pid AS school, m.name AS mrc
  FROM (FROM ecoles | spatial.locate 'mrc') AS e
  JOIN mrc AS m ON e.fid = m.fid
  ORDER BY school"
```
```mdtest-output
{school:1,mrc:"La Jacques-Cartier"}
{school:2,mrc:"La Jacques-Cartier"}
{school:3,mrc:"La Côte-de-Beaupré"}
```

L'école 4 se trouve dans la ville de Québec, hors des deux MRC : elle ne produit aucune ligne. Un `LEFT JOIN` à partir
d'`ecoles` la conserve, avec une MRC null.

---

**Combien de terrains contaminés chaque MRC contient-elle ?** Dénombrez les lignes de `spatial.locate` par polygone :

```mdtest-input terrains.json
{"pid":101,"lon":-71.45,"lat":46.9}
{"pid":102,"lon":-71.3,"lat":47.1}
{"pid":103,"lon":-71.0,"lat":47.0}
{"pid":104,"lon":-70.9,"lat":47.05}
{"pid":105,"lon":-70.8,"lat":47.2}
```
```mdtest-command dir=lib
super db -attach ~/lake create -q -orderby pid terrains
super db -attach ~/lake load -q -use terrains ~/terrains.json
super db -attach ~/lake -s -c "import spatial
  from terrains | spatial.locate 'mrc'
  | aggregate sites:=count() by fid | sort fid"
```
```mdtest-output
{fid:10,sites:2}
{fid:11,sites:3}
```

Une couche se prépare une seule fois : les mêmes tables `geo_bands` et `geo_boxes` servent aux écoles comme aux
terrains.

## Voir aussi {#see-also}

- [ST_Intersects](https://postgis.net/docs/ST_Intersects.html),
  [ST_Contains](https://postgis.net/docs/ST_Contains.html),
  [ST_Covers](https://postgis.net/docs/ST_Covers.html) de PostGIS
- [spatial.de9im_staged](geo_de9im.md), pour les paires de polygones
