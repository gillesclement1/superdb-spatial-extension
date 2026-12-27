# geo_locate {#geo_locate}

*Opérateur*

les polygones d'une couche qui contiennent chaque point

## Synopsis {#synopsis}

```
geo_prepare_locate
geo_locate <layer>
```
```
geo_prepare_locate  entrée:  {layer: string, fid: int64, geometry: MultiPolygon}
                    charge:  tables geo_bands, geo_boxes
geo_locate          entrée:  {pid: any, lon: float64, lat: float64}
                    sortie:  {pid: any, fid: int64, loc: int64}
```

Bibliothèque : `geo-rel.spq`.  Équivalents PostGIS : `ST_Intersects(point, polygon)`,
`ST_Contains(polygon, point)`, `ST_Covers(polygon, point)`.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | aucune : `loc` vaut 1 à l'intérieur, 2 sur la frontière |
| Hypothèse sur les coordonnées | longitude et latitude, arrondies à 1e-7 degré (environ 1 cm) ; arêtes droites en longitude et latitude.  Transformez d'abord une couche projetée avec [st_transform](../functions/st_transform.md) |
| Cas limites | un point dans aucun polygone : aucune ligne ; un point sur une frontière commune à deux polygones : une ligne pour chacun |
| Limites | s'exécute sous `super db`, sur une couche préparée une fois ; les polygones doivent être valides |
| Voir aussi | [st_contains, st_covers](../functions/st_predicates.md) pour un seul point, [Joindre sur un prédicat spatial](../../joins.md), [Boîtes, index et jointures spatiales](../../geospatial/boxes.md) |

## Description {#description}

L'opérateur `geo_locate` trouve, pour chaque point `{pid, lon, lat}`, les
polygones de la couche `<layer>` qui le contiennent.  Il produit une ligne
`{pid, fid, loc}` par polygone `fid` qui contient le point `pid` :
- `loc` vaut 1 quand le point est à l'intérieur du polygone ;
- `loc` vaut 2 quand il est sur la frontière.

Un point hors de tous les polygones ne donne aucune ligne.  Un point sur une
frontière commune à deux polygones donne une ligne pour chacun.

En termes PostGIS, `loc` 1 ou 2 correspond à `ST_Intersects` (et à `ST_Covers`), et
`loc` 1 seul à `ST_Contains`, qui est faux pour un point sur la frontière.
PostGIS trouve les polygones candidats avec un index GiST sur leurs boîtes
englobantes, puis teste chacun.  `geo_locate` fait de même avec des jointures :
- chaque point rencontre les boîtes des polygones proches dans une grille à
  plusieurs niveaux ;
- il est ensuite testé contre les arêtes de ces polygones qui croisent sa
  latitude, trouvées par une jointure sur des bandes horizontales.

Les polygones doivent d'abord être préparés, une fois, avec `geo_prepare_locate`.
Cet opérateur charge les tables `geo_bands` et `geo_boxes` de la base de données
courante, communes à toutes les couches (chaque ligne porte son champ `layer`).  Une couche
peut être préparée en plusieurs requêtes, par plages de `fid`, pour borner la
mémoire.

Différences avec PostGIS :
- le test est exact : les coordonnées sont arrondies à 1e-7 degré (environ 1 cm),
  et le test du nombre de croisements s'exécute sur des entiers en `int64`.  Un point
  situé exactement sur une arête est toujours trouvé sur la frontière, ce que la
  virgule flottante ne peut garantir ;
- il est planaire en longitude et latitude, comme `geometry` de PostGIS (et non
  `geography`) : une arête est le segment droit entre ses extrémités en degrés.
  `geo_prepare_locate` refuse un polygone en coordonnées projetées, avec une
  erreur qui le nomme (voir [geo_prepare](geo_prepare.md)) ; un point en
  coordonnées projetées se trouve hors de tous les polygones et n'a aucune ligne ;
- les polygones doivent être valides (anneaux fermés, sans auto-intersection).

## Exemples {#examples}

---

Deux carrés adjacents qui partagent le méridien -71,2, et quatre points : dans le
carré ouest, sur le côté commun, hors des deux, dans le carré est.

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

Créez une base de données, chargez les couches, et préparez les polygones comme couche `regions` :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_bands" "fid geo_boxes" "fid regions" "pid pts"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use regions ~/regions.json
super db -attach ~/lake load -q -use pts ~/pts.json
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "from regions | values {layer:'regions', fid, geometry} | geo_prepare_locate"
super db -attach ~/lake -s -c "from geo_boxes"
```
```mdtest-output
{layer:"regions",fid:1,x0:-713000000,y0:468000000,x1:-712000000,y1:469000000}
{layer:"regions",fid:2,x0:-712000000,y0:468000000,x1:-711000000,y1:469000000}
```

Les boîtes sont en unités de 1e-7 degré (-713000000 correspond à -71,3°), et les deux boîtes partagent le côté x = -712000000.
Une boîte ne fait que sélectionner les polygones candidats : un point dans une boîte peut encore être hors de son polygone,
ce que tranche le test exact de `geo_locate`.

---

Syntaxe en pipeline : le point 2 est sur la frontière des deux carrés, le point 3
n'est dans aucun.

```mdtest-command dir=lib
super db -attach ~/lake -I geo-rel.spq -s -c "from pts | geo_locate 'regions' | sort pid, fid"
```
```mdtest-output
{pid:1,fid:1,loc:1}
{pid:2,fid:1,loc:2}
{pid:2,fid:2,loc:2}
{pid:4,fid:2,loc:1}
```

Les coordonnées sont d'abord arrondies au 1e-7 degré le plus proche : un point à moins de 5e-8 degré d'un côté (quelques
millimètres) est donc sur ce côté.  À la longitude -71,20000004, un point obtient `loc` 2 dans les deux carrés ; à
-71,20000006, `loc` 1 dans West.

---

SQL : le nom de la région de chaque point, intérieur seulement (comme
`ST_Contains`) :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-rel.spq -s -c "
  SELECT p.pid AS pid, m.name AS name
  FROM (FROM pts | geo_locate 'regions') AS p
  JOIN regions AS m ON p.fid = m.fid
  WHERE p.loc = 1
  ORDER BY pid"
```
```mdtest-output
{pid:1,name:"West"}
{pid:4,name:"East"}
```

Le point 2 disparaît parce qu'il se trouve sur la frontière des deux carrés, comme `ST_Contains` l'écarterait ; avec
`p.loc <= 2` (`ST_Intersects`), il sortirait deux fois, une fois dans chaque carré.

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Jointures et relations](../../benchmarks.md#joins-and-relations) dans les Bancs d'essai.*

---

**Dans quelle MRC se trouve chaque école?**  Deux municipalités régionales de comté (MRC) au nord de Québec, dessinées
grossièrement en rectangles, et quatre écoles données par leurs coordonnées :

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
super db -attach ~/lake -I geo-rel.spq -o /dev/null -c "from mrc | values {layer:'mrc', fid, geometry} | geo_prepare_locate"
super db -attach ~/lake -I geo-rel.spq -s -c "
  SELECT e.pid AS school, m.name AS mrc
  FROM (FROM ecoles | geo_locate 'mrc') AS e
  JOIN mrc AS m ON e.fid = m.fid
  ORDER BY school"
```
```mdtest-output
{school:1,mrc:"La Jacques-Cartier"}
{school:2,mrc:"La Jacques-Cartier"}
{school:3,mrc:"La Côte-de-Beaupré"}
```

L'école 4 est dans la ville de Québec, hors des deux MRC : elle n'a aucune ligne.  Un `LEFT JOIN` à partir d'`ecoles` la
garde, avec une MRC null.

---

**Combien de terrains contaminés chaque MRC contient-elle?**  Comptez les lignes de `geo_locate` par polygone :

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
super db -attach ~/lake -I geo-rel.spq -s -c "
  from terrains | geo_locate 'mrc'
  | aggregate sites:=count() by fid | sort fid"
```
```mdtest-output
{fid:10,sites:2}
{fid:11,sites:3}
```

Une couche se prépare une seule fois : les mêmes tables `geo_bands` et `geo_boxes` répondent pour les écoles et pour les
terrains.

## Voir aussi {#see-also}

- [ST_Intersects](https://postgis.net/docs/ST_Intersects.html),
  [ST_Contains](https://postgis.net/docs/ST_Contains.html),
  [ST_Covers](https://postgis.net/docs/ST_Covers.html) de PostGIS
- [geo_de9im_staged](geo_de9im.md), pour les paires de polygones
