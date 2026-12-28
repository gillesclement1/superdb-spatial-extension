# geo_intersection_area {#geo_intersection_area}

*Opérateur*

Calcule la superficie des intersections de deux couches de polygones, et la longueur des lignes à l'intérieur des
polygones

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

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-area.spq`. Équivalents PostGIS :
`ST_Area(ST_Intersection(a, b)::geography)`, `ST_Length(ST_Intersection(line, polygon)::geography)`.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | `m2` : mètres carrés sur l'ellipsoïde WGS 84 ; `pa`, `pb` : parts comprises entre 0 et 1 ; `m` : mètres |
| Hypothèse sur les coordonnées | longitude et latitude |
| Cas limites | paires dont les frontières se touchent seulement : 0 ; paires disjointes : aucune ligne ; polygone qui traverse l'antiméridien ou dont les parties se chevauchent : une erreur à la place de la ligne |
| Limites | s'exécute sous `super db`, sur des couches préparées une fois pour toutes ; si des polygones d'une même couche se chevauchent, les parts comptent deux fois le même terrain |
| Voir aussi | [geo_area](geo_area.md) pour la superficie de chaque polygone, [geo_overlay](../multi-step/geo_overlay.md) pour construire les intersections comme polygones |

## Description {#description}

Pour chaque polygone `a` de la couche `<la>` et chaque polygone `b` de la couche `<lb>` dont les rectangles englobants
s'intersectent, `geo_intersection_area <la>, <lb>` renvoie la superficie géodésique de a ∩ b en m² (WGS 84). Les paires
dont les frontières se touchent seulement reçoivent 0 ; les paires disjointes ne produisent aucune ligne.

L'opérateur ne construit jamais l'intersection. Si chaque anneau est orienté de sorte que l'intérieur se trouve à
gauche, la frontière de a ∩ b se compose de la partie de la frontière de a située dans b et de la partie de la frontière
de b située dans a. Sa superficie est la somme des trapèzes géodésiques de ces portions (le S12 de Karney, comme dans
[geo_area](geo_area.md)). Une perturbation symbolique résout les cas dégénérés des sommets et des arêtes partagés :
chaque test reste ainsi exact en `int64`, et aucun point d'intersection n'est arrondi.

`geo_area_shares` ajoute la part de chaque polygone couverte par l'intersection : `pa = m2 / area(a)`,
`pb = m2 / area(b)`. L'interpolation pondérée par la superficie exige précisément ces parts : une valeur associée à a
est attribuée à b dans la proportion `pa`.

Pour chaque ligne `a` de la couche `<la>` (préparée avec `geo_prepare_lines`) et chaque polygone `b` de la couche
`<lb>`, `geo_length_in <la>, <lb>` renvoie la longueur géodésique, en mètres, de la partie de a située dans b, si
elle n'est pas nulle.

Le calcul s'effectue en trois étapes, chacune constituée d'une requête :
1. préparez chaque couche de polygones avec `geo_prepare_area`, ou une couche de lignes avec `geo_prepare_lines` (voir
   [geo_prepare](geo_prepare.md)) ;
2. chargez `geo_crossings <la>, <lb>` dans la table `geo_across` ;
3. lancez `geo_intersection_area`, `geo_area_shares` ou `geo_length_in`.

Différences avec PostGIS :
- l'opérateur traite des couches entières en une seule opération, à partir d'une jointure sur les rectangles englobants,
  et non une paire à la fois ;
- un segment de ligne situé sur la frontière d'un polygone n'est attribué qu'à un seul côté. Les longueurs d'une ligne
  dans des polygones qui pavent le plan s'additionnent donc pour redonner sa longueur, alors que `ST_Intersection`
  conserve ce segment dans les deux polygones ;
- les coordonnées doivent être en longitude et en latitude : `geo_prepare_area` et `geo_prepare_lines` refusent un
  polygone ou une ligne en coordonnées projetées, avec une erreur qui le nomme (voir [geo_prepare](geo_prepare.md)) ;
- l'opérateur découpe les portions selon des arêtes rectilignes en longitude et en latitude (comme le type `geometry`),
  puis mesure leur superficie comme [geo_area](geo_area.md), en traitant chaque arête comme une géodésique. Sur des
  couches de polygones réelles, les superficies concordent à quelques mètres carrés près avec une implémentation native
  (intersection de GEOS, superficie de GeographicLib), et les longueurs des lignes, à quelques millimètres près ;
- les polygones doivent être valides. L'opérateur écarte par paires une arête et son inverse exacte dans un même
  polygone (deux parties qui partagent une arête, un trou et l'île qui le remplit, une pointe), puis parcourt l'anneau
  portion par portion. Il mesure donc ce polygone comme l'union de ses parties, comme le ferait `ST_Union`, et non
  `ST_MakeValid`, dont la règle de parité fait qu'une île placée dans un trou l'annule. Des parties qui ne partagent
  qu'une portion d'arête sont elles aussi mesurées comme leur union, à environ 1e-5 près en valeur relative. (Les arêtes
  partagées coupent celles de l'autre polygone, dont les segments suivent alors d'autres géodésiques : 28 600 m² sur
  2 548 km² dans les tests.) Les vérifications suivantes renvoient une valeur d'erreur à la place d'une ligne :
  - l'antiméridien : l'opérateur refuse un polygone qui atteint à la fois -180 et 180 degrés de longitude (et y est
    donc découpé en parties), avec l'erreur `geo_intersection_area: polygon b reaches both -180 and 180 degrees of longitude (cut at the
    antimeridian): not supported`. Dans le plan de la longitude et de la latitude, ses deux côtés restent séparés, et
    la superficie serait fausse (`geo_length_in` ne fait pas cette vérification) ;
  - la profondeur : le long de la frontière de a, les croisements de la frontière de b alternent entre entrée et
    sortie, à partir de la profondeur que `_geo_plocate` trouve à l'une des extrémités de ses arêtes (et de même pour
    b par rapport à a). Des parties qui se chevauchent, ou une partie donnée deux fois, rompent cette alternance :
    `geo_intersection_area: depth 2 or -1 in polygon b (crossings that do not alternate between entering
    and leaving)` (la paire, la couche et le fid figurent dans son `on`) ; `geo_length_in` fait la même vérification ;
  - l'excédent : une superficie de a ∩ b qui dépasse celle du plus petit polygone de plus de 1 % et de plus de 1 m²
    (`a`, `b`, `m2`, `area_a` et `area_b` figurent dans son `on`). Le seuil de 1 % offre une tolérance pour les longues
    arêtes : un croisement se trouve sur la droite en longitude et en latitude, alors que la superficie de l'arête est
    celle de sa géodésique. Une longue arête coupée à un croisement ne suit donc plus exactement sa géodésique. Une
    paire valide peut ainsi dépasser le plus petit polygone de 0,12 % (pour un polygone de 4 sommets), comme avec GEOS
    et SpatiaLite.

  Un cas échappe à ces vérifications : une partie située dans une autre partie du même polygone, qu'aucune frontière ne
  croise, quand toutes deux se trouvent à l'intérieur de l'autre polygone. Sa superficie compte alors deux fois, dans m2
  et dans la superficie du polygone lui-même ; l'excédent ne la révèle donc pas non plus. Situer un point de chacune de
  ces chaînes dans son propre polygone permettrait de la détecter, mais doublait l'occupation mémoire lors des essais
  sur les municipalités du Québec. Lancez plutôt [geo_validate](geo_validate.md) sur les couches susceptibles de
  contenir de telles parties. `geo_area_shares` fait les mêmes vérifications.

  Occupation mémoire : les vérifications ajoutent de 0 % à 30 % au pic de la requête de mesure. Ce surcoût provient
  principalement du calcul de la profondeur à une extrémité d'arête de chaque chaîne sécante (une seconde passe de
  `_geo_plocate`). Le pic passe de 2,47 à 2,91 Go sur les sections de vote du Québec de 2025 croisées avec les sections
  de vote fédérales, de 1,93 à 2,51 Go sur celles de 2015, et de 986 Mo à 1,03 Go sur les municipalités croisées avec
  les régions.

## Exemples {#examples}

---

Prenons trois couches. La couche `regions` contient deux carrés adjacents de 0,1° de côté ; la couche `zones`, un
rectangle qui chevauche les deux et un petit carré à l'intérieur de West ; la couche `rd`, une route qui traverse les
deux carrés.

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

Le côté commun divise la zone 1 en deux moitiés ; la zone 2 se trouve entièrement à l'intérieur de West.

---

<a id="geo_area_shares"></a>Calculons les parts utiles à une interpolation pondérée par la superficie (syntaxe de pipeline) :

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

Chaque moitié de la zone 1 (0,05° sur 0,06°) couvre environ 30 % d'un carré de 0,1°, d'où un `pb` de 0,3. Les `pa` d'une
zone totalisent 1 seulement parce que les régions la couvrent entièrement. La partie d'une zone située hors de toute
région ne produit aucune ligne : sa part serait donc perdue lors d'une interpolation.

---

<a id="geo_length_in"></a>Mesurons en SQL la longueur de la route dans chaque région :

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

West contient le tronçon de 0,1° qui longe le parallèle 46,85° (7 627 m, selon `geod` de PROJ). East contient les
derniers 0,05° de ce tronçon, puis le tronçon orienté vers le nord jusqu'à 46,9° (3 813 + 5 558 m). Les parties situées
à l'ouest de -71,3° et au nord de 46,9° n'appartiennent à aucune région et n'apparaissent dans aucune ligne : les deux
lignes totalisent 17,0 km sur une route de 26,4 km.

## Usages courants {#common-uses}

*Performances à grande échelle : [Jointures et relations](../../benchmarks.md#joins-and-relations) dans les Bancs
d'essai.*

Prenons deux municipalités régionales de comté (MRC) au nord de Québec et cinq aires protégées ou récréatives, toutes
représentées par des rectangles approximatifs. Le parc national chevauche les deux MRC, et le Mont-Sainte-Anne se trouve
à l'intérieur de La Côte-de-Beaupré. Duchesnay chevauche la limite ouest de La Jacques-Cartier, la chute Montmorency se
trouve hors des deux MRC, et le parc de la Plage-Jacques-Cartier touche La Jacques-Cartier le long de sa limite sud.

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
Ajoutons deux rivières, représentées par des lignes :

```mdtest-input rivieres.json
{"fid":21,"name":"Rivière Jacques-Cartier","geometry":{"type":"MultiLineString","coordinates":[[[-71.4,47.35],[-71.45,47.1],[-71.55,46.9],[-71.75,46.68]]]}}
{"fid":22,"name":"Rivière Montmorency","geometry":{"type":"MultiLineString","coordinates":[[[-71.1,47.3],[-71.15,47.1],[-71.15,46.89]]]}}
```

Chargez et préparez ces couches dans la base de données des exemples :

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

**Combien de km² du parc national se trouvent dans chaque MRC ?**

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq -s -c "
  geo_intersection_area 'aires', 'mrc' | where a == 1 | values {mrc:b, km2:round(m2 / 1e4) / 100} | sort mrc"
```
```mdtest-output
{mrc:10,km2:505.9}
{mrc:11,km2:252.95}
```

---

**Quelle part de chaque MRC est protégée ?** `pb` donne la part de la MRC couverte par chaque aire ; additionnez ces
parts par MRC :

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

Dans cet exemple, les aires ne se chevauchent pas. Si elles se chevauchaient (un parc et une réserve faunique, par
exemple), il faudrait d'abord les fusionner ([geo_overlay](../multi-step/geo_overlay.md)), sans quoi les parts
compteraient deux fois le même terrain.

---

**Combien de kilomètres de chaque rivière traversent chaque MRC ?**

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-area.spq -s -c "
  geo_length_in 'rivieres', 'mrc' | values {river:a, mrc:b, km:round(m / 100) / 10} | sort river, mrc"
```
```mdtest-output
{river:21,mrc:10,km:52.5}
{river:22,mrc:11,km:44.8}
```

Seules les parties situées à l'intérieur d'une MRC produisent une ligne. Le cours supérieur de la Jacques-Cartier, au
nord de 47,3°, et son cours inférieur, au sud-ouest de La Jacques-Cartier, n'appartiennent à aucune MRC de cet exemple.

## Voir aussi {#see-also}

- PostGIS [ST_Intersection](https://postgis.net/docs/ST_Intersection.html), [ST_Area](https://postgis.net/docs/ST_Area.html)
- [geo_prepare](geo_prepare.md), [geo_area](geo_area.md), [geo_de9im_staged](geo_de9im.md)
