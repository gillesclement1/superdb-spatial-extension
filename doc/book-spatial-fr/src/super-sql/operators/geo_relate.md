# spatial.relate {#spatialrelate}

*Opérateur*

Détermine, pour des paires de polygones de deux couches, s'ils s'intersectent et si l'un est dans l'autre

## Synopsis {#synopsis}

```
spatial.contacts <la>, <lb>
spatial.relate <la>, <lb>
```
```
spatial.contacts  sortie: {la: string, lb: string, a: int64, b: int64, x: bool, t: bool}   (à charger dans contacts)
spatial.relate    entrée: {a: int64, b: int64}
              sortie: {a: int64, b: int64, intersects: bool, within: bool | null}
```

Bibliothèque : `geo-rel.spq`. Équivalents PostGIS : `ST_Intersects(a, b)` et `ST_Within(a, b)` (soit
`ST_Contains(b, a)`), pour deux polygones.

## En un coup d'œil {#at-a-glance}

| | |
|---|---|
| Unités | aucune : `intersects` et `within` sont des bool |
| Hypothèse sur les coordonnées | longitude et latitude, arrondies à 1e-7 degré ; arêtes rectilignes en longitude et en latitude. Transformez d'abord une couche projetée avec [spatial.transform](../functions/st_transform.md) |
| Cas limites | un anneau situé entièrement sur la frontière de l'autre polygone : `within` est null |
| Limites | uniquement des polygones, censés être valides ; aucune matrice DE-9IM (pour les prédicats « touche » et « chevauche », et pour la matrice, voir [spatial.de9im_staged](geo_de9im.md)) |
| Voir aussi | [Relations](../../geospatial/relations.md), [spatial.locate](geo_locate.md) pour les points |

## Description {#description}

Préparez d'abord les deux couches avec [spatial.prepare](geo_prepare.md) (les cinq tables).

`spatial.contacts <la>, <lb>` recherche, en une seule passe pour les deux couches, les paires de polygones dont les
frontières se rencontrent. `x` est vrai lorsque deux arêtes se croisent transversalement, et `t` lorsqu'elles se
touchent (sommet situé sur une arête, ou arêtes qui se superposent le long d'un segment). Les lignes produites sont
chargées dans la table `contacts`.

`spatial.relate <la>, <lb>` transforme ensuite des paires `{a, b}` (le `fid` a de la couche `<la>`, le `fid` b de la
couche `<lb>`) en lignes `{a, b, intersects, within}`. On lui fournit habituellement les paires dont les
rectangles englobants se rencontrent. Dans la sortie :
- `intersects` est vrai lorsque les polygones ont au moins un point en commun ;
- `within` est vrai lorsque a se trouve à l'intérieur de b, contacts de frontière permis (`ST_Within(a, b)`).

Lorsque les frontières ne se croisent pas, l'opérateur détermine la relation en situant un sommet de chaque anneau par
rapport à l'autre polygone. Un seul cas reste indéterminé : celui d'un anneau situé entièrement sur la frontière de
l'autre polygone ; `within` vaut alors null. Malgré son nom, `spatial.relate` ne renvoie pas de matrice DE-9IM,
contrairement à `ST_Relate` de PostGIS : employez [spatial.de9im_staged](geo_de9im.md) pour obtenir la matrice complète et
les autres prédicats.

Pour limiter l'utilisation de la mémoire, vous pouvez fournir les paires par lots (par exemple les paires d'une plage de
`fid` de `<la>`), à raison d'une requête par lot.

Différences avec PostGIS :
- le test est exact sur des coordonnées arrondies à 1e-7 degré (tests d'orientation en `int64`) ;
- l'opérateur ne traite que des polygones, censés être valides, dans le plan des longitudes et des latitudes, comme
  le type `geometry` de PostGIS (`spatial.prepare` refuse un polygone en coordonnées projetées, voir
  [spatial.prepare](geo_prepare.md)).

## Exemples {#examples}

---

La couche `regions` contient deux carrés adjacents. La couche `zones` contient un rectangle à cheval sur les deux
(1), un petit carré à l'intérieur de West (2) et un carré éloigné (3).

```mdtest-input regions.json
{"fid":1,"name":"West","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]]}}
{"fid":2,"name":"East","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]]}}
```
```mdtest-input zones.json
{"fid":1,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.25,46.82],[-71.15,46.82],[-71.15,46.88],[-71.25,46.88],[-71.25,46.82]]]]}}
{"fid":2,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.28,46.82],[-71.26,46.82],[-71.26,46.84],[-71.28,46.84],[-71.28,46.82]]]]}}
{"fid":3,"geometry":{"type":"MultiPolygon","coordinates":[[[[-71.0,46.8],[-70.9,46.8],[-70.9,46.9],[-71.0,46.9],[-71.0,46.8]]]]}}
```

Préparez les deux couches, puis recherchez leurs contacts :

```mdtest-command dir=lib
super db init -q ~/lake
for t in "fid geo_rings" "eid geo_edges" "key geo_cells" "key geo_bands" "fid geo_boxes" "a contacts" \
         "fid regions" "fid zones"; do
  super db -attach ~/lake create -q -orderby $t
done
super db -attach ~/lake load -q -use regions ~/regions.json
super db -attach ~/lake load -q -use zones ~/zones.json
for l in regions zones; do
  super db -attach ~/lake -o /dev/null -c "import spatial from $l | values {layer:'$l', fid, geometry} | spatial.prepare"
done
super db -attach ~/lake -o /dev/null -c "import spatial spatial.contacts 'zones', 'regions' | load contacts"
super db -attach ~/lake -s -c "from contacts | values {a, b, x, t} | sort a, b"
```
```mdtest-output
{a:1,b:1,x:true,t:false}
{a:1,b:2,x:true,t:false}
```

Seule la zone 1 a des contacts : ses côtés croisent le côté commun des deux carrés. La zone 2, à l'intérieur de West
sans toucher sa frontière, et la zone 3, éloignée, n'en ont aucun. `spatial.relate` détermine la relation de ces paires
en situant un sommet de chaque anneau.

---

En syntaxe pipe, sélectionnons chaque paire dont les rectangles englobants se rencontrent (d'après la table
`geo_boxes`), puis appliquons les prédicats :

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  from geo_boxes | where layer == 'zones'
  | join (from geo_boxes | where layer == 'regions') as {Z, M}
    on Z.x0 <= M.x1 and Z.x1 >= M.x0 and Z.y0 <= M.y1 and Z.y1 >= M.y0
  | values {a:Z.fid, b:M.fid}
  | spatial.relate 'zones', 'regions'
  | sort a, b"
```
```mdtest-output
{a:1,b:1,intersects:true,within:false}
{a:1,b:2,intersects:true,within:false}
{a:2,b:1,intersects:true,within:true}
```

La zone 3 n'obtient aucune ligne : son rectangle englobant ne rencontre aucun rectangle englobant de région, et la
jointure des candidats l'écarte donc avant `spatial.relate`. Une paire absente de l'entrée n'est pas déclarée disjointe
(`intersects` faux) : elle est simplement absente de la sortie.

---

En SQL, une requête sélectionne les paires candidates ; l'opérateur et l'ajout des noms suivent, car une requête SQL
peut être prolongée par des opérateurs de pipeline. Après un opérateur qui contient lui-même des jointures, écrivez la
dernière jointure sous la forme `fork (pass) (from regions) | join as {R, M}`. La forme
`join (from regions) as {R, M}` y est refusée (« join requires two upstream parallel query paths »).

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  SELECT z.fid AS a, m.fid AS b
  FROM geo_boxes AS z JOIN geo_boxes AS m
    ON z.x0 <= m.x1 AND z.x1 >= m.x0 AND z.y0 <= m.y1 AND z.y1 >= m.y0
  WHERE z.layer = 'zones' AND m.layer = 'regions'
  | spatial.relate 'zones', 'regions'
  | where within
  | fork (pass) (from regions)
  | join as {R, M} on R.b = M.fid
  | values {zone:R.a, region:M.name}"
```
```mdtest-output
{zone:2,region:"West"}
```

## Usages courants {#common-uses}

*Performances à grande échelle : [Jointures et relations](../../benchmarks.md#joins-and-relations) dans les Bancs
d'essai.*

Considérons deux municipalités régionales de comté (MRC) au nord de Québec et cinq aires protégées ou récréatives,
toutes représentées approximativement par des rectangles. Le parc national chevauche les deux MRC ; le Mont-Sainte-Anne
se trouve à l'intérieur de La Côte-de-Beaupré ; Duchesnay croise la limite ouest de La Jacques-Cartier ; la chute
Montmorency se trouve hors des deux ; enfin, le parc de la Plage-Jacques-Cartier touche La Jacques-Cartier le long de sa
limite sud.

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

Chargez et préparez les deux couches dans la base de données des exemples, puis recherchez leurs contacts :

```mdtest-command dir=lib
for t in "fid mrc" "fid aires"; do super db -attach ~/lake create -q -orderby $t; done
for l in mrc aires; do
  super db -attach ~/lake load -q -use $l ~/$l.json
  super db -attach ~/lake -o /dev/null -c "import spatial from $l | values {layer:'$l', fid, geometry} | spatial.prepare"
done
super db -attach ~/lake -o /dev/null -c "import spatial spatial.contacts 'aires', 'mrc' | load contacts"
super db -attach ~/lake -s -c "from contacts | where la == 'aires' | values {a, b, x, t} | sort a, b"
```
```mdtest-output
{a:1,b:10,x:true,t:false}
{a:1,b:11,x:true,t:false}
{a:3,b:10,x:true,t:false}
{a:5,b:10,x:false,t:true}
```

Le parc national et Duchesnay croisent les limites d'une MRC (`x`) ; le parc de la Plage-Jacques-Cartier ne fait que
toucher l'une d'elles (`t`).

---

**Dans quelle MRC se trouve chaque aire protégée, et quelles aires chevauchent une limite ?**

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  from geo_boxes | where layer == 'aires'
  | join (from geo_boxes | where layer == 'mrc') as {A, M}
    on A.x0 <= M.x1 and A.x1 >= M.x0 and A.y0 <= M.y1 and A.y1 >= M.y0
  | values {a:A.fid, b:M.fid}
  | spatial.relate 'aires', 'mrc'
  | where intersects
  | values {area:a, mrc:b, whole:within} | sort area, mrc"
```
```mdtest-output
{area:1,mrc:10,whole:false}
{area:1,mrc:11,whole:false}
{area:2,mrc:11,whole:true}
{area:3,mrc:10,whole:false}
{area:5,mrc:10,whole:false}
```

Le Mont-Sainte-Anne (2) se trouve entièrement dans La Côte-de-Beaupré (11). Le parc national (1) s'étend sur les deux
MRC, sans être entièrement dans aucune ; Duchesnay (3) est en partie dans La Jacques-Cartier. Le parc de la
Plage-Jacques-Cartier (5) touche cette MRC : `intersects` est vrai, même pour une simple frontière commune, et
`within` est faux. La chute Montmorency (4) ne rencontre aucune MRC.

---

**Dénombrer les aires protégées entièrement à l'intérieur de chaque MRC**, avec les noms :

```mdtest-command dir=lib
super db -attach ~/lake -s -c "import spatial
  SELECT a.fid AS a, m.fid AS b
  FROM geo_boxes AS a JOIN geo_boxes AS m
    ON a.x0 <= m.x1 AND a.x1 >= m.x0 AND a.y0 <= m.y1 AND a.y1 >= m.y0
  WHERE a.layer = 'aires' AND m.layer = 'mrc'
  | spatial.relate 'aires', 'mrc'
  | where within
  | fork (pass) (from mrc)
  | join as {R, M} on R.b = M.fid
  | aggregate areas:=count() by mrc:=M.name"
```
```mdtest-output
{mrc:"La Côte-de-Beaupré",areas:1}
```

## Voir aussi {#see-also}

- PostGIS [ST_Intersects](https://postgis.net/docs/ST_Intersects.html), [ST_Within](https://postgis.net/docs/ST_Within.html)
- [spatial.de9im_staged](geo_de9im.md), la matrice complète ; [spatial.prepare](geo_prepare.md)
