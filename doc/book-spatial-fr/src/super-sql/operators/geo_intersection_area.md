# geo_intersection_area {#geo_intersection_area}

*Opérateur*

superficie des intersections de deux couches de polygones, et longueur des lignes à l'intérieur des polygones

## Synopsis {#synopsis}

```
geo_prepare_area
geo_prepare_lines
geo_crossings <la>, <lb>
geo_intersection_area <la>, <lb>
geo_area_shares <la>, <lb>
geo_length_in <la>, <lb>
```
```
geo_crossings          sortie: lignes à charger dans geo_across
geo_intersection_area  sortie: {a: int64, b: int64, m2: float64}
geo_area_shares        sortie: {a: int64, b: int64, m2: float64, pa: float64, pb: float64}
geo_length_in          sortie: {a: int64, b: int64, m: float64}
```

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-area.spq`.  Équivalents dans PostGIS :
`ST_Area(ST_Intersection(a, b)::geography)`, `ST_Length(ST_Intersection(line, polygon)::geography)`.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `m2` en mètres carrés sur l'ellipsoïde WGS 84 ; `pa`, `pb` : des parts entre 0 et 1 ; `m` en mètres |
| Hypothèse sur les coordonnées | longitude et latitude |
| Cas limites | paires dont les frontières ne font que se toucher : 0 ; paires qui ne se rencontrent pas : aucune ligne ; un polygone qui traverse l'antiméridien, ou dont les parties se chevauchent : une erreur à la place de la ligne |
| Limites | s'exécute sous `super db`, sur des couches préparées une fois ; des polygones qui se chevauchent dans une même couche comptent deux fois le même terrain dans les parts |
| Voir aussi | [geo_area](geo_area.md) pour la superficie de chaque polygone, [geo_overlay](../multi-step/geo_overlay.md) pour construire les intersections comme polygones |

## Description {#description}

`geo_intersection_area <la>, <lb>` donne, pour chaque polygone `a` de la couche `<la>` et `b` de la couche `<lb>` dont les
boîtes se rencontrent, la superficie géodésique de a ∩ b en m² (WGS 84).  Les paires dont les frontières ne font que se
toucher reçoivent 0 ; les paires qui ne se rencontrent pas ne donnent aucune ligne.

L'intersection n'est jamais construite.  Si chaque anneau est orienté avec l'intérieur à gauche, la frontière de a ∩ b
est la partie de la frontière de a qui se trouve dans b, plus la partie de la frontière de b qui se trouve dans a.  Sa
superficie est la somme des trapèzes géodésiques (le S12 de Karney, comme [geo_area](geo_area.md)) de ces morceaux.  Les
sommets et les arêtes partagés sont départagés par une perturbation symbolique : chaque test reste ainsi exact en `int64`
et aucun point d'intersection n'est arrondi.

`geo_area_shares` ajoute la part de chaque polygone que couvre l'intersection : `pa = m2 / area(a)`,
`pb = m2 / area(b)`.  C'est ce dont l'interpolation pondérée par la superficie a besoin : une valeur de a va à b dans la
proportion `pa`.

`geo_length_in <la>, <lb>` donne, pour chaque ligne `a` de la couche `<la>` (préparée avec `geo_prepare_lines`) et chaque
polygone `b` de la couche `<lb>`, la longueur géodésique en mètres de la partie de a qui se trouve dans b, quand elle
n'est pas nulle.

Les étapes, une requête chacune :
1. préparez chaque couche de polygones avec `geo_prepare_area`, ou une couche de lignes avec `geo_prepare_lines` (voir
   [geo_prepare](geo_prepare.md)) ;
2. chargez `geo_crossings <la>, <lb>` dans la table `geo_across` ;
3. lancez `geo_intersection_area`, `geo_area_shares` ou `geo_length_in`.

Différences avec PostGIS :
- des couches entières d'un coup, à partir d'une jointure sur les boîtes, et non une paire à la fois ;
- un morceau de ligne posé sur la frontière d'un polygone va d'un seul côté : les longueurs d'une ligne dans des polygones
  qui pavent le plan s'additionnent donc pour donner sa longueur (`ST_Intersection` le garde dans les deux polygones) ;
- les coordonnées doivent être en longitude et latitude : `geo_prepare_area` et `geo_prepare_lines` refusent un polygone
  ou une ligne en coordonnées projetées, avec une erreur qui le nomme (voir [geo_prepare](geo_prepare.md)) ;
- les morceaux sont découpés avec des arêtes droites en longitude et latitude (comme `geometry`) ; leur superficie est
  ensuite mesurée comme le fait [geo_area](geo_area.md), chaque arête étant prise comme une géodésique.  Sur de vraies
  couches de polygones, les superficies concordent à quelques mètres carrés près avec une implémentation native
  (intersection de GEOS, superficie de GeographicLib), et les longueurs des lignes à quelques millimètres près ;
- les polygones doivent être valides.  Une arête et son inverse exacte dans un même polygone (deux parties qui partagent
  une arête, un trou et l'île qui le remplit, une pointe) sont écartées par paires, et l'anneau est suivi morceau par
  morceau : ce polygone est donc mesuré comme l'union de ses parties (comme le donne `ST_Union` ; pas `ST_MakeValid`, dont
  la règle de parité fait qu'une île dans un trou l'annule).  Des parties qui ne partagent qu'une portion d'arête sont
  elles aussi mesurées comme leur union, à environ 1e-5 de la superficie près (les arêtes partagées coupent les arêtes de
  l'autre polygone, dont les morceaux suivent d'autres géodésiques : 28 600 m² sur 2 548 km² dans les tests).  Ces
  vérifications donnent une valeur d'erreur à la place d'une ligne :
  - l'antiméridien : un polygone qui atteint à la fois -180 et 180 degrés de longitude (découpé là en parties) est
    refusé, `geo_intersection_area: polygon b reaches both -180 and 180 degrees of longitude (cut at the
    antimeridian): not supported` ; le plan de la longitude et de la latitude tient ses deux côtés séparés, et la
    superficie serait fausse (`geo_length_in` ne le vérifie pas) ;
  - la profondeur : le long de la frontière de a, les croisements de la frontière de b alternent entre entrée et sortie, à
    partir de la profondeur que `_geo_plocate` trouve à l'une des extrémités de ses arêtes (et ceux de b par rapport à a) ;
    des parties qui se chevauchent, ou une partie donnée deux fois, rompent cette alternance :
    `geo_intersection_area: depth 2 or -1 in polygon b (crossings that do not alternate between entering
    and leaving)` (la paire, la couche et le fid dans son `on`) ; `geo_length_in` vérifie la même chose ;
  - l'excédent : une superficie de a ∩ b qui dépasse le plus petit polygone de plus de 1 % et de 1 m² (`a`, `b`, `m2`,
    `area_a` et `area_b` dans son `on`).  Le 1 % est une marge pour les longues arêtes : un croisement se trouve sur la
    droite en longitude et latitude, alors que la superficie de l'arête est celle de sa géodésique ; une longue arête
    coupée à un croisement ne garde donc pas exactement sa géodésique.  Une paire valide peut dépasser le plus petit
    polygone de 0,12 % (un polygone de 4 sommets), comme avec GEOS et SpatiaLite.

  Non détecté : une partie située dans une autre partie du même polygone, qu'aucune frontière ne croise, toutes deux à
  l'intérieur de l'autre polygone (sa superficie compte deux fois, dans m2 et dans la superficie du polygone lui-même :
  l'excédent ne le révèle donc pas non plus).  Situer un point de chacune de ces chaînes dans son propre polygone le
  détecterait, mais doublait la mémoire sur les municipalités du Québec ; lancez [geo_validate](geo_validate.md) sur les
  couches qui peuvent contenir de telles parties.  `geo_area_shares` vérifie la même chose.

  Mémoire : les vérifications ajoutent de 0 % à 30 % au pic de la requête de mesure, surtout la profondeur située à une
  extrémité d'arête de chaque chaîne qui croise (une seconde passe de `_geo_plocate`) : de 2,47 à 2,91 Go sur les
  sections de vote du Québec de 2025 croisées avec les sections de vote fédérales, de 1,93 à 2,51 Go sur celles de 2015,
  de 986 Mo à 1,03 Go sur les municipalités croisées avec les régions.

## Exemples {#examples}

---

Couche `regions` : deux carrés adjacents de 0,1°.  Couche `zones` : un rectangle à cheval sur les deux, et un petit carré
à l'intérieur de West.  Couche `rd` : une route qui traverse les deux carrés.

```mdtest-input regions.json
{"fid":1,"name":"West","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"name":"East","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]]}}
```
```mdtest-input zones.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.82],[-71.15,46.82],[-71.15,46.88],[-71.25,46.88],[-71.25,46.82]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.28,46.82],[-71.26,46.82],[-71.26,46.84],[-71.28,46.84],[-71.28,46.82]]]]}}
```
```mdtest-input rd.json
{"fid":1,"geometry":{"type":"MultiLineString","coordinates":[[[-71.35,46.85],[-71.15,46.85],[-71.15,46.95]]]}}
```

```mdtest-command dir=lib
I="-I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq"
super db init -q ~/lake
for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a geo_across" "fid regions" "fid zones" "fid rd"; do
  super db -attach ~/lake create -q -orderby $t
done
for l in regions zones rd; do super db -attach ~/lake load -q -use $l ~/$l.json; done
for l in regions zones; do
  super db -attach ~/lake $I -o /dev/null -c "from $l | values {layer:'$l', fid, geometry} | geo_prepare_area"
done
super db -attach ~/lake $I -o /dev/null -c "from rd | values {layer:'rd', fid, geometry} | geo_prepare_lines"
super db -attach ~/lake $I -o /dev/null -c "geo_crossings 'zones', 'regions' | load geo_across"
super db -attach ~/lake $I -o /dev/null -c "geo_crossings 'rd', 'regions' | load geo_across"
super db -attach ~/lake $I -s -c "geo_intersection_area 'zones', 'regions' | values {a, b, ha:round(m2 / 100.0) / 100.0} | sort a, b"
```
```mdtest-output
{a:1,b:1,ha:2543.59}
{a:1,b:2,ha:2543.59}
{a:2,b:1,ha:339.27}
```

La zone 1 est coupée en deux moitiés par le côté commun ; la zone 2 se trouve entièrement à l'intérieur de West.

---

<a id="geo_area_shares"></a>Les parts, pour une interpolation pondérée par la superficie (syntaxe en pipeline) :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq -s -c "
  geo_area_shares 'zones', 'regions'
  | values {a, b, pa:round(pa * 1000.0) / 1000.0, pb:round(pb * 1000.0) / 1000.0}
  | sort a, b"
```
```mdtest-output
{a:1,b:1,pa:0.5,pb:0.3}
{a:1,b:2,pa:0.5,pb:0.3}
{a:2,b:1,pa:1.,pb:0.04}
```

Chaque moitié de la zone 1 (0,05° sur 0,06°) couvre environ 30 % d'un carré de 0,1°, d'où `pb` 0,3.  Les `pa` d'une zone
ne s'additionnent pour donner 1 que parce que les régions la couvrent entièrement : la partie d'une zone hors de toute
région n'a aucune ligne, et une interpolation perd sa part.

---

<a id="geo_length_in"></a>La longueur de la route dans chaque région, en SQL :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq -s -c "
  SELECT b AS region, round(m) AS metres
  FROM (geo_length_in 'rd', 'regions')
  ORDER BY region"
```
```mdtest-output
{region:1,metres:7627.}
{region:2,metres:9372.}
```

West contient le tronçon de 0,1° le long de 46,85° (7 627 m, selon la mesure de `geod` de PROJ), East les derniers 0,05°
de ce tronçon plus la montée jusqu'à 46,9° (3 813 + 5 558 m).  Les parties à l'ouest de -71,3° et au nord de 46,9° ne se
trouvent dans aucune région et n'apparaissent dans aucune ligne : les deux lignes totalisent 17,0 km d'une route de
26,4 km.

## Usages courants {#common-uses}

*La vitesse à grande échelle : [Jointures et relations](../../benchmarks.md#joins-and-relations) dans les Bancs d'essai.*

Deux municipalités régionales de comté (MRC) au nord de Québec et cinq aires protégées ou récréatives, toutes tracées
en rectangles grossiers : le parc national est à cheval sur les deux MRC, le Mont-Sainte-Anne se trouve à l'intérieur de
La Côte-de-Beaupré, Duchesnay croise la limite ouest de La Jacques-Cartier, la chute Montmorency est hors des deux, et le
parc de la Plage-Jacques-Cartier touche La Jacques-Cartier le long de sa limite sud.

```mdtest-input mrc.json
{"fid":10,"name":"La Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.6,46.85],[-71.25,46.85],[-71.25,47.3],[-71.6,47.3],[-71.6,46.85]]]]}}
{"fid":11,"name":"La Côte-de-Beaupré","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.9],[-70.6,46.9],[-70.6,47.4],[-71.25,47.4],[-71.25,46.9]]]]}}
```
```mdtest-input aires.json
{"fid":1,"name":"Parc national de la Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.55,47.05],[-71.1,47.05],[-71.1,47.25],[-71.55,47.25],[-71.55,47.05]]]]}}
{"fid":2,"name":"Mont-Sainte-Anne","geometry":{"type":"MultiPolygon","coordinates":[[[[-70.95,47.05],[-70.85,47.05],[-70.85,47.12],[-70.95,47.12],[-70.95,47.05]]]]}}
{"fid":3,"name":"Station touristique Duchesnay","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.68,46.86],[-71.58,46.86],[-71.58,46.89],[-71.68,46.89],[-71.68,46.86]]]]}}
{"fid":4,"name":"Parc de la Chute-Montmorency","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.16,46.88],[-71.14,46.88],[-71.14,46.895],[-71.16,46.895],[-71.16,46.88]]]]}}
{"fid":5,"name":"Parc de la Plage-Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.45,46.82],[-71.4,46.82],[-71.4,46.85],[-71.45,46.85],[-71.45,46.82]]]]}}
```
Et deux rivières, tracées comme des lignes :

```mdtest-input rivieres.json
{"fid":21,"name":"Rivière Jacques-Cartier","geometry":{"type":"MultiLineString","coordinates":[[[-71.4,47.35],[-71.45,47.1],[-71.55,46.9],[-71.75,46.68]]]}}
{"fid":22,"name":"Rivière Montmorency","geometry":{"type":"MultiLineString","coordinates":[[[-71.1,47.3],[-71.15,47.1],[-71.15,46.89]]]}}
```

Chargez-les et préparez-les dans la base de données des exemples :

```mdtest-command dir=lib
I="-I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq"
for t in "fid mrc" "fid aires" "fid rivieres"; do super db -attach ~/lake create -q -orderby $t; done
for l in mrc aires rivieres; do super db -attach ~/lake load -q -use $l ~/$l.json; done
for l in mrc aires; do
  super db -attach ~/lake $I -o /dev/null -c "from $l | values {layer:'$l', fid, geometry} | geo_prepare_area"
done
super db -attach ~/lake $I -o /dev/null -c "from rivieres | values {layer:'rivieres', fid, geometry} | geo_prepare_lines"
super db -attach ~/lake $I -o /dev/null -c "geo_crossings 'aires', 'mrc' | load geo_across"
super db -attach ~/lake $I -o /dev/null -c "geo_crossings 'rivieres', 'mrc' | load geo_across"
super db -attach ~/lake -s -c "from geo_across | count()"
```
```mdtest-output
48
```

---

**Combien de km² du parc national se trouvent dans chaque MRC?**

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq -s -c "
  geo_intersection_area 'aires', 'mrc' | where a == 1 | values {mrc:b, km2:round(m2 / 1e4) / 100} | sort mrc"
```
```mdtest-output
{mrc:10,km2:505.9}
{mrc:11,km2:252.95}
```

---

**Quelle part de chaque MRC est protégée?**  `pb` est la part de la MRC couverte par chaque aire ; additionnez-les par MRC :

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq -s -c "
  geo_area_shares 'aires', 'mrc'
  | aggregate km2:=sum(m2) / 1e6, share:=sum(pb) by b
  | values {mrc:b, km2:round(km2), pct:round(share * 1000) / 10} | sort mrc"
```
```mdtest-output
{mrc:10,km2:511.,pct:38.4}
{mrc:11,km2:312.,pct:11.4}
```

Les aires ne se chevauchent pas ici ; là où elles se chevauchent (un parc et une réserve faunique), fusionnez-les d'abord
([geo_overlay](../multi-step/geo_overlay.md)), sinon les parts comptent deux fois le même terrain.

---

**Combien de km de chaque rivière traversent chaque MRC?**

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq -s -c "
  geo_length_in 'rivieres', 'mrc' | values {river:a, mrc:b, km:round(m / 100) / 10} | sort river, mrc"
```
```mdtest-output
{river:21,mrc:10,km:52.5}
{river:22,mrc:11,km:44.8}
```

Seules les parties à l'intérieur d'une MRC ont une ligne : le cours supérieur de la Jacques-Cartier, au nord de 47,3°, et
son cours inférieur, au sud-ouest de La Jacques-Cartier, ne sont dans aucune MRC de cet exemple.

## Voir aussi {#see-also}

- PostGIS [ST_Intersection](https://postgis.net/docs/ST_Intersection.html), [ST_Area](https://postgis.net/docs/ST_Area.html)
- [geo_prepare](geo_prepare.md), [geo_area](geo_area.md), [geo_de9im_staged](geo_de9im.md)
