# spatial.de9im_staged {#spatialde9im_staged}

*Opérateur*

Calcule la matrice DE-9IM de chaque paire de polygones de deux couches dont les rectangles englobants se rencontrent,
ainsi que les prédicats qui en découlent ([fonctions geo9_*](../functions/geo9_predicates.md))

## Synopsis {#synopsis}

```
spatial.prepare_area
spatial.de9im_contacts <la>, <lb>
spatial.de9im_points <la>, <lb>
spatial.de9im_locate_points <layer>, <side>
spatial.de9im_nlocate_points <lb>
spatial.de9im_staged <la>, <lb>
spatial.de9im <la>, <lb>
```
```
sortie de spatial.de9im_staged et de spatial.de9im: {a: int64, b: int64, im: string}
```

Bibliothèque : `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `geo-area.spq`, `geo-de9im.spq`. Équivalents PostGIS :
`ST_Relate(geomA, geomB)`, ainsi que `ST_Intersects`, `ST_Disjoint`, `ST_Touches`, `ST_Overlaps`, `ST_Equals`,
`ST_Within`, `ST_Contains`, `ST_Covers`, `ST_CoveredBy` et `ST_ContainsProperly`.

## Description {#description}

Le [modèle à 9 intersections étendu aux dimensions](https://en.wikipedia.org/wiki/DE-9IM) (DE-9IM) décrit la façon
dont deux géométries a et b se rencontrent. Il donne la dimension de l'intersection entre l'intérieur (I), la
frontière (B) et l'extérieur (E) de a, d'une part, et chacun de ces trois ensembles de b, d'autre part. La matrice
s'écrit sous forme d'une chaîne de 9 caractères, ligne par ligne (II IB IE BI BB BE EI EB EE), où chaque caractère
vaut :
- `2` pour une surface ;
- `1` pour une ligne ;
- `0` pour des points ;
- `F` pour une intersection vide.

`ST_Relate(a, b)` renvoie cette chaîne. Chaque prédicat spatial correspond à un motif de la chaîne : par exemple,
deux polygones se touchent quand leurs frontières se rencontrent, mais que leurs intérieurs restent disjoints.

`spatial.de9im_staged <la>, <lb>` renvoie `{a, b, im}` : une ligne pour chaque paire formée d'un polygone `a` de la couche
`<la>` et d'un polygone `b` de la couche `<lb>` dont les rectangles englobants se rencontrent, avec dans `im` la matrice
de la paire. Les [fonctions `geo9_*`](../functions/geo9_predicates.md) traduisent une matrice en prédicats, selon la
sémantique de PostGIS pour deux polygones.

Le calcul de la matrice se fait par étapes. Chaque étape est une requête qui charge une table de la base de données
courante, si bien que chacune dispose de sa propre mémoire :
1. `spatial.prepare_area` prépare chaque couche : arêtes orientées, cellules, bandes, rectangles englobants. Cette
   préparation se fait une fois par couche, au besoin par lots de `fid`.
2. `spatial.de9im_contacts <la>, <lb>` trouve les paires d'arêtes qui se croisent ou se touchent, et les charge dans
   `spatial.de9im_contacts`.
3. `spatial.de9im_points` choisit les points à situer pour les paires dont les frontières ne se croisent pas transversalement :
   le milieu de chaque tronçon d'une arête coupée aux sommets de l'autre polygone, et un sommet de chaque anneau. Ces
   points vont dans `geo9_pts`.
4. `spatial.de9im_locate_points` situe ces points dans l'autre polygone. `spatial.de9im_nlocate_points` indique, pour un tronçon situé
   sur l'autre frontière, si les deux intérieurs se trouvent du même côté. Les deux opérateurs chargent `geo9_locs`.
5. `spatial.de9im_staged` assemble les matrices.

Une fois `spatial.de9im_contacts` chargée, `spatial.de9im <la>, <lb>` calcule les mêmes matrices en une seule requête, qui
regroupe les étapes 3 à 5. Cette forme est plus simple, mais toutes ses branches s'exécutent en même temps : son pic
de mémoire égale donc la somme de leurs pics, alors que le calcul par étapes ne dépasse jamais le plus grand d'entre
eux.

Différences avec PostGIS :
- l'opérateur produit les paires en bloc pour deux couches entières, à partir d'une jointure sur leurs rectangles
  englobants, au lieu de les calculer une à une. Il ne produit pas les paires dont les rectangles englobants ne se
  rencontrent pas (matrice `FF2FF1212`) ;
- la matrice est exacte : les coordonnées sont arrondies à 1e-7 degré, et chaque test est un test d'orientation sur
  des entiers `int64`. L'opérateur ne construit jamais de point d'intersection. PostGIS (GEOS), lui, calcule en
  virgule flottante binaire. Sur 7 285 paires de polygones réels, deux matrices diffèrent dans leur case BB : un
  sommet se trouve exactement sur une arête en représentation décimale, mais pas en binaire ;
- l'opérateur ne traite que des polygones (`MultiPolygon`), qui doivent être valides ;
- le calcul est planaire en longitude et en latitude, comme avec le type `geometry` de PostGIS.

## Exemples {#examples}

---

Prenons un carré a et cinq polygones b :
- b1 chevauche a ;
- b2 partage un côté avec a ;
- b3 se trouve à l'intérieur de a ;
- b4 est égal à a ;
- b5 touche a en un coin.

```mdtest-input a.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,0],[2,2],[0,2],[0,0]]]]}}
```
```mdtest-input b.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[1,1],[3,1],[3,3],[1,3],[1,1]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[2,0],[4,0],[4,2],[2,2],[2,0]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[0.5,0.5],[1.5,0.5],[1.5,1.5],[0.5,1.5],[0.5,0.5]]]]}}
{"fid":4,"geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[2,0],[2,2],[0,2],[0,0]]]]}}
{"fid":5,"geometry":{"type":"MultiPolygon","coordinates":[[[[2,2],[3,2],[3,3],[2,3],[2,2]]]]}}
```

Exécutons les étapes, avec les couches chargées dans les tables `la` et `lb` :

```mdtest-command dir=lib
super db init -q ~/lake9
for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a de9im_contacts" \
         "a geo9_pts" "a geo9_locs" "fid la" "fid lb"; do
  super db -attach ~/lake9 create -q -orderby $t
done
super db -attach ~/lake9 load -q -use la ~/a.json
super db -attach ~/lake9 load -q -use lb ~/b.json
for l in la lb; do
  super db -attach ~/lake9 -o /dev/null -c "import spatial from $l | values {layer:'$l', fid, geometry} | spatial.prepare_area"
done
super db -attach ~/lake9 -o /dev/null -c "import spatial spatial.de9im_contacts 'la', 'lb' | load de9im_contacts"
super db -attach ~/lake9 -o /dev/null -c "import spatial spatial.de9im_points 'la', 'lb' | load geo9_pts"
super db -attach ~/lake9 -o /dev/null -c "import spatial spatial.de9im_locate_points 'lb', 0 | load geo9_locs"
super db -attach ~/lake9 -o /dev/null -c "import spatial spatial.de9im_locate_points 'la', 1 | load geo9_locs"
super db -attach ~/lake9 -o /dev/null -c "import spatial spatial.de9im_nlocate_points 'lb' | load geo9_locs"
super db -attach ~/lake9 -s -c "import spatial spatial.de9im_staged 'la', 'lb' | sort b"
```
```mdtest-output
{a:1,b:1,im:"212101212"}
{a:1,b:2,im:"FF2F11212"}
{a:1,b:3,im:"212FF1FF2"}
{a:1,b:4,im:"2FFF1FFF2"}
{a:1,b:5,im:"FF2F01212"}
```

PostGIS renvoie les mêmes matrices avec `ST_Relate(a, b)`.

b2 et b5 ne diffèrent que dans la case BB : 1 pour le côté commun, 0 pour le coin commun. Les contacts sont évalués
après l'arrondi à 1e-7 degré. Ainsi, b5, à 4e-8 degré du coin, obtient tout de même `FF2F01212`, alors que GEOS, en
virgule flottante, renvoie `FF2FF1212` (disjoint).

Calculons les mêmes matrices en une seule requête, avec `spatial.de9im` :

```mdtest-command dir=lib
super db -attach ~/lake9 -s -c "import spatial spatial.de9im 'la', 'lb' | sort b"
```
```mdtest-output
{a:1,b:1,im:"212101212"}
{a:1,b:2,im:"FF2F11212"}
{a:1,b:3,im:"212FF1FF2"}
{a:1,b:4,im:"2FFF1FFF2"}
{a:1,b:5,im:"FF2F01212"}
```

---

Avec la syntaxe de pipeline, déduisons les prédicats des matrices :

```mdtest-command dir=lib
super db -attach ~/lake9 -s -c "import spatial
  spatial.de9im_staged 'la', 'lb'
  | sort b
  | values {b, touches:spatial.im_touches(im), overlaps:spatial.im_overlaps(im),
            contains:spatial.im_contains(im), equals:spatial.im_equals(im)}"
```
```mdtest-output
{b:1,touches:false,overlaps:true,contains:false,equals:false}
{b:2,touches:true,overlaps:false,contains:false,equals:false}
{b:3,touches:false,overlaps:false,contains:true,equals:false}
{b:4,touches:false,overlaps:false,contains:true,equals:true}
{b:5,touches:true,overlaps:false,contains:false,equals:false}
```

b3 et b4 sont tous deux contenus dans a. `spatial.im_containsproperly` les distingue : true pour b3, false pour b4, dont
la frontière se confond avec celle de a.

---

En SQL, cherchons les paires où a contient b. Comme dans PostGIS, un polygone contient un polygone qui lui est égal.

```mdtest-command dir=lib
super db -attach ~/lake9 -s -c "import spatial
  SELECT a, b, im
  FROM (spatial.de9im_staged 'la', 'lb')
  WHERE spatial.im_contains(im)
  ORDER BY b"
```
```mdtest-output
{a:1,b:3,im:"212FF1FF2"}
{a:1,b:4,im:"2FFF1FFF2"}
```

## Usages courants {#common-uses}

*Performances à grande échelle : [Jointures et relations](../../benchmarks.md#joins-and-relations) dans les Bancs d'essai.*

Prenons deux municipalités régionales de comté (MRC) au nord de Québec et cinq aires protégées ou récréatives, toutes
tracées en rectangles approximatifs. Le parc national chevauche les deux MRC ; le Mont-Sainte-Anne se trouve dans
La Côte-de-Beaupré ; Duchesnay traverse la limite ouest de La Jacques-Cartier ; la chute Montmorency se trouve hors des
deux MRC ; enfin, le parc de la Plage-Jacques-Cartier touche La Jacques-Cartier le long de sa limite sud.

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

Exécutons les étapes dans une base de données distincte, car `geo9_pts` et `geo9_locs` ne contiennent les points que
d'une seule paire de couches à la fois :

```mdtest-command dir=lib
super db init -q ~/lakeq
for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a de9im_contacts" \
         "a geo9_pts" "a geo9_locs" "fid mrc" "fid aires"; do
  super db -attach ~/lakeq create -q -orderby $t
done
for l in mrc aires; do
  super db -attach ~/lakeq load -q -use $l ~/$l.json
  super db -attach ~/lakeq -o /dev/null -c "import spatial from $l | values {layer:'$l', fid, geometry} | spatial.prepare_area"
done
super db -attach ~/lakeq -o /dev/null -c "import spatial spatial.de9im_contacts 'aires', 'mrc' | load de9im_contacts"
super db -attach ~/lakeq -o /dev/null -c "import spatial spatial.de9im_points 'aires', 'mrc' | load geo9_pts"
super db -attach ~/lakeq -o /dev/null -c "import spatial spatial.de9im_locate_points 'mrc', 0 | load geo9_locs"
super db -attach ~/lakeq -o /dev/null -c "import spatial spatial.de9im_locate_points 'aires', 1 | load geo9_locs"
super db -attach ~/lakeq -s -c "from de9im_contacts | count()"
```
```mdtest-output
9
```

L'étape `spatial.de9im_nlocate_points 'mrc'` ne produit aucune ligne pour ces couches. Or un chargement vide provoque une
erreur (« empty transaction ») : nous omettons donc cette étape ici. Exécutez-la et chargez ses lignes lorsqu'elle
en produit.

---

**Quelle relation chaque aire protégée entretient-elle avec chaque MRC ?** Calculons la matrice et nommons la
relation :

```mdtest-command dir=lib
super db -attach ~/lakeq -s -c "import spatial
  spatial.de9im_staged 'aires', 'mrc'
  | values {area:a, mrc:b, im, relation:spatial.im_within(im) ? 'within' : spatial.im_overlaps(im) ? 'overlaps' : spatial.im_touches(im) ? 'touches' : 'disjoint'}
  | sort area, mrc"
```
```mdtest-output
{area:1,mrc:10,im:"212101212",relation:"overlaps"}
{area:1,mrc:11,im:"212101212",relation:"overlaps"}
{area:2,mrc:11,im:"2FF1FF212",relation:"within"}
{area:3,mrc:10,im:"212101212",relation:"overlaps"}
{area:5,mrc:10,im:"FF2F11212",relation:"touches"}
```

Contrairement à [spatial.relate](geo_relate.md), la matrice distingue une frontière commune (touche) d'une surface
commune (chevauche). Le Mont-Sainte-Anne et La Jacques-Cartier, dont les rectangles englobants ne se rencontrent pas,
n'ont aucune ligne.

---

**Les aires protégées qui ne font que toucher une MRC.** Pour énumérer les parcs situés le long de sa limite,
employons `spatial.de9im` en SQL, en une seule requête :

```mdtest-command dir=lib
super db -attach ~/lakeq -s -c "import spatial
  SELECT a, b FROM (spatial.de9im 'aires', 'mrc') WHERE spatial.im_touches(im)"
```
```mdtest-output
{a:5,b:10}
```

## Voir aussi {#see-also}

- PostGIS [ST_Relate](https://postgis.net/docs/ST_Relate.html),
  [ST_Touches](https://postgis.net/docs/ST_Touches.html),
  [ST_Overlaps](https://postgis.net/docs/ST_Overlaps.html),
  [ST_Contains](https://postgis.net/docs/ST_Contains.html)
- [spatial.locate](geo_locate.md) : pour les points
